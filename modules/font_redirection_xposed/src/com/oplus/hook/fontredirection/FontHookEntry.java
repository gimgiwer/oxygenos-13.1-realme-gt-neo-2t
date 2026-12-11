package com.oplus.hook.fontredirection;

import android.app.Activity;
import android.app.KeyguardManager;
import android.app.Notification;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.content.res.AssetManager;
import android.content.res.Resources;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Typeface;
import android.database.ContentObserver;
import android.database.Cursor;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.provider.Settings;
import android.service.notification.StatusBarNotification;
import android.text.SpannableString;
import android.text.SpannableStringBuilder;
import android.text.Spanned;
import android.text.TextPaint;
import android.text.style.ForegroundColorSpan;
import android.text.style.ReplacementSpan;
import android.text.style.TypefaceSpan;
import android.util.DisplayMetrics;
import android.util.Log;
import android.util.TypedValue;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.view.ViewGroup;
import android.view.ViewParent;
import android.widget.RemoteViews;
import android.widget.TextView;

import dalvik.system.DexClassLoader;
import de.robv.android.xposed.IXposedHookLoadPackage;
import de.robv.android.xposed.IXposedHookZygoteInit;
import de.robv.android.xposed.XC_MethodHook;
import de.robv.android.xposed.XC_MethodReplacement;
import de.robv.android.xposed.XposedBridge;
import de.robv.android.xposed.XposedHelpers;
import de.robv.android.xposed.callbacks.XC_LoadPackage;

import java.io.File;
import java.lang.ref.WeakReference;
import java.lang.reflect.Field;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.WeakHashMap;
import java.util.concurrent.ConcurrentHashMap;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public class FontHookEntry implements IXposedHookZygoteInit, IXposedHookLoadPackage {
    private static final String TAG = "FontHook";
    private static boolean sGlobalsHooked = false;
    private static final Map<Integer, Typeface> sTypefaceCache = new ConcurrentHashMap<>();
    private static final Set<View> sStyledHosts = Collections.synchronizedSet(Collections.newSetFromMap(new WeakHashMap<View, Boolean>()));
    private static final Map<View, ContentObserver> sClockObservers = Collections.synchronizedMap(new WeakHashMap<>());

    private static class SafeStatClockObserver extends ContentObserver {
        private final WeakReference<TextView> mTvRef;

        SafeStatClockObserver(Handler h, TextView tv) {
            super(h);
            mTvRef = new WeakReference<>(tv);
        }

        @Override
        public void onChange(boolean selfChange, Uri uri) {
            TextView tv = mTvRef.get();
            if (tv != null) {
                applyStatClockSeconds(tv);
            }
        }
    }

    private static class SafeQSClockObserver extends ContentObserver {
        private final WeakReference<TextView> mTvRef;

        SafeQSClockObserver(Handler h, TextView tv) {
            super(h);
            mTvRef = new WeakReference<>(tv);
        }

        @Override
        public void onChange(boolean selfChange, Uri uri) {
            TextView tv = mTvRef.get();
            if (tv != null) {
                applyQSClockSeconds(tv);
            }
        }
    }

    private static boolean isClockFont(String path) {
        if (path == null) {
            return false;
        }
        String lower = path.toLowerCase(Locale.ROOT);
        return lower.contains("clockgx") ||
               lower.contains("clockpgx") ||
               lower.contains("clockproportional") ||
               lower.contains("nhg_display") ||
               lower.contains("oneplus_font_display");
    }

    public static Typeface getGeistTypeface(int weight) {
        Typeface cached = sTypefaceCache.get(weight);
        if (cached != null) {
            return cached;
        }
        try {
            File fontFile = new File("/system/fonts/Geist-VariableFont_wght.ttf");
            if (!fontFile.exists()) {
                fontFile = new File("/system/fonts/Geist-Regular.ttf");
            }
            if (fontFile.exists()) {
                Typeface tf = new Typeface.Builder(fontFile)
                    .setFontVariationSettings("'wght' " + weight)
                    .setWeight(weight)
                    .build();
                if (tf != null) {
                    sTypefaceCache.put(weight, tf);
                    return tf;
                }
            }
        } catch (Throwable t) {
            Log.w(TAG, "[FontHook] Failed Typeface.Builder for weight " + weight + ": " + t);
        }
        try {
            Typeface base = Typeface.create("sans-serif", Typeface.NORMAL);
            Typeface tf = Typeface.create(base, weight, false);
            if (tf != null) {
                sTypefaceCache.put(weight, tf);
                return tf;
            }
        } catch (Throwable t) {
            Log.w(TAG, "[FontHook] Failed Typeface.create for weight " + weight + ": " + t);
        }
        Typeface fallback = Typeface.create("sans-serif", weight >= 700 ? Typeface.BOLD : Typeface.NORMAL);
        sTypefaceCache.put(weight, fallback);
        return fallback;
    }

    public static Typeface getBlackGeistTypeface() {
        return getGeistTypeface(900);
    }

    private static boolean isTargetFont(String path) {
        if (path == null) {
            return false;
        }
        String lower = path.toLowerCase(Locale.ROOT);
        return lower.contains("clockgx") ||
               lower.contains("clockpgx") ||
               lower.contains("clockproportional") ||
               lower.contains("oplussans") ||
               lower.contains("oneplussans") ||
               lower.contains("syssans") ||
               lower.contains("sysfont") ||
               lower.contains("nhg_") ||
               lower.contains("oneplus_font");
    }

    private static synchronized void hookTypefaceGlobals() {
        if (sGlobalsHooked) {
            return;
        }
        sGlobalsHooked = true;

        // 1. Hook Typeface.createFromAsset(AssetManager, String)
        try {
            XposedHelpers.findAndHookMethod(
                Typeface.class,
                "createFromAsset",
                AssetManager.class,
                String.class,
                new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        String path = (String) param.args[1];
                        if (isClockFont(path)) {
                            String msg = "[FontHook] Intercepted Typeface.createFromAsset (clock): " + path + " -> Geist Black 900";
                            Log.i(TAG, msg);
                            XposedBridge.log(msg);
                            param.setResult(getBlackGeistTypeface());
                        } else if (isTargetFont(path)) {
                            String msg = "[FontHook] Intercepted Typeface.createFromAsset: " + path + " -> sans-serif";
                            Log.i(TAG, msg);
                            XposedBridge.log(msg);
                            param.setResult(Typeface.create("sans-serif", Typeface.NORMAL));
                        }
                    }
                }
            );
            XposedBridge.log("[FontHook] Hooked Typeface.createFromAsset successfully");
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed to hook Typeface.createFromAsset: " + t);
        }

        // 2. Hook Typeface.Builder.build() to intercept assets opened via Builder
        try {
            XposedHelpers.findAndHookMethod(
                Typeface.Builder.class,
                "build",
                new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        try {
                            String path = (String) XposedHelpers.getObjectField(param.thisObject, "mPath");
                            if (isClockFont(path)) {
                                String msg = "[FontHook] Intercepted Typeface.Builder.build (clock): " + path + " -> Geist Black 900";
                                Log.i(TAG, msg);
                                XposedBridge.log(msg);
                                param.setResult(getBlackGeistTypeface());
                            } else if (isTargetFont(path)) {
                                String msg = "[FontHook] Intercepted Typeface.Builder.build for: " + path + " -> sans-serif";
                                Log.i(TAG, msg);
                                XposedBridge.log(msg);
                                param.setResult(Typeface.create("sans-serif", Typeface.NORMAL));
                            }
                        } catch (Throwable ignored) {
                        }
                    }
                }
            );
            XposedBridge.log("[FontHook] Hooked Typeface.Builder.build successfully");
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed to hook Typeface.Builder.build: " + t);
        }

        // 3. Hook Typeface.create(String familyName, int style)
        try {
            XposedHelpers.findAndHookMethod(
                Typeface.class,
                "create",
                String.class,
                int.class,
                new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        String familyName = (String) param.args[0];
                        if (isClockFont(familyName)) {
                            param.setResult(getBlackGeistTypeface());
                        } else if (isTargetFont(familyName)) {
                            param.args[0] = "sans-serif";
                        }
                    }
                }
            );
            XposedBridge.log("[FontHook] Hooked Typeface.create(String, int) successfully");
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed to hook Typeface.create(String, int): " + t);
        }

        // 4. Hook ResourcesImpl.loadFont(Resources, TypedValue, int) - hot path without heavy IPC logging
        try {
            XposedHelpers.findAndHookMethod(
                "android.content.res.ResourcesImpl",
                null,
                "loadFont",
                Resources.class,
                TypedValue.class,
                int.class,
                new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        TypedValue value = (TypedValue) param.args[1];
                        if (value != null && value.string != null) {
                            String path = value.string.toString();
                            if (isClockFont(path)) {
                                param.setResult(getBlackGeistTypeface());
                            } else if (isTargetFont(path)) {
                                param.setResult(Typeface.create("sans-serif", Typeface.NORMAL));
                            }
                        }
                    }
                }
            );
            XposedBridge.log("[FontHook] Hooked ResourcesImpl.loadFont successfully");
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed to hook ResourcesImpl.loadFont: " + t);
        }
    }

    @Override
    public void initZygote(StartupParam startupParam) throws Throwable {
        String msg = "[FontHook] Initializing in Zygote (systemServer=" + startupParam.startsSystemServer + ")";
        Log.i(TAG, msg);
        XposedBridge.log(msg);
        hookTypefaceGlobals();
    }

    @Override
    public void handleLoadPackage(XC_LoadPackage.LoadPackageParam lpparam) throws Throwable {
        if (lpparam == null || lpparam.classLoader == null) {
            return;
        }

        String loadMsg = "[FontHook] handleLoadPackage: " + lpparam.packageName + " (process=" + lpparam.processName + ")";
        Log.i(TAG, loadMsg);
        XposedBridge.log(loadMsg);

        // Ensure global typeface hooks are active in this process
        hookTypefaceGlobals();

        // Vendor classes interception
        hookKeyguardUtils(lpparam.classLoader);
        hookAllKeyguardViews(lpparam.classLoader);
        // TypefaceLoader & EgTypefaceLoader handled natively by SysSans-En-Regular.ttf in /system/fonts/
        hookAodMedia(lpparam);
        hookLauncherWidgets(lpparam);
        if ("com.android.settings".equals(lpparam.packageName)) {
            hookSettingsClockPreference(lpparam.classLoader);
        }
        if ("com.android.systemui".equals(lpparam.packageName)) {
            hookDateView(lpparam.classLoader);
            hookStatClock(lpparam.classLoader);
            hookOplusQSClock(lpparam.classLoader);
            hookAodNotificationFiltering(lpparam.classLoader);
        }
        if ("net.oneplus.widget".equals(lpparam.packageName) ||
            "com.oneplus.deskclock".equals(lpparam.packageName)) {
            hookOnePlusWidget(lpparam.classLoader);
        }
        if ("com.oneplus.deskclock".equals(lpparam.packageName)) {
            hookDeskClock(lpparam.classLoader);
        }
        if ("com.oplus.camera".equals(lpparam.packageName)) {
            hookCameraLockscreenReview(lpparam.classLoader);
        }

        // Dynamic ClassLoader interception for AOD & plugins
        hookDynamicClassLoaders(lpparam);
    }

    private static final Set<Class<?>> sHookedClockViews = Collections.newSetFromMap(new ConcurrentHashMap<>());
    private static final Set<Class<?>> sHookedTextViews = Collections.newSetFromMap(new ConcurrentHashMap<>());
    private static final Set<Class<?>> sHookedStrokeTextViews = Collections.newSetFromMap(new ConcurrentHashMap<>());

    private void hookAllKeyguardViews(ClassLoader cl) {
        if (cl == null) return;
        try {
            Class<?> c1 = XposedHelpers.findClassIfExists("com.oplusos.keyguard.OpKeyguardClockInfoView", cl);
            if (c1 != null) hookKeyguardClockInfoViewClass(c1);
            Class<?> c2 = XposedHelpers.findClassIfExists("com.oplus.egview.widget.OpKeyguardClockInfoView", cl);
            if (c2 != null) hookKeyguardClockInfoViewClass(c2);
            Class<?> t1 = XposedHelpers.findClassIfExists("com.oplusos.keyguard.OpKeyguardOplusTextView", cl);
            if (t1 != null) hookOpKeyguardOplusTextViewClass(t1);
            Class<?> t2 = XposedHelpers.findClassIfExists("com.oplus.egview.widget.OpKeyguardOplusTextView", cl);
            if (t2 != null) hookOpKeyguardOplusTextViewClass(t2);
            Class<?> st1 = XposedHelpers.findClassIfExists("com.oplusos.keyguard.OpKeyguardStrokeTextView", cl);
            if (st1 != null) hookOpKeyguardStrokeTextViewClass(st1);
            Class<?> st2 = XposedHelpers.findClassIfExists("com.oplus.egview.widget.OpKeyguardStrokeTextView", cl);
            if (st2 != null) hookOpKeyguardStrokeTextViewClass(st2);
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Error in hookAllKeyguardViews: " + t);
        }
    }

    private void hookDynamicClassLoaders(XC_LoadPackage.LoadPackageParam lpparam) {
        // Intercept DexClassLoader construction
        try {
            XposedHelpers.findAndHookConstructor(
                DexClassLoader.class,
                String.class,
                String.class,
                String.class,
                ClassLoader.class,
                new XC_MethodHook() {
                    @Override
                    protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                        ClassLoader dexCl = (ClassLoader) param.thisObject;
                        hookAllKeyguardViews(dexCl);
                    }
                }
            );
        } catch (Throwable ignored) {
        }



        // SystemUI specific: AODPluginManager.initForeignPackage
        if ("com.android.systemui".equals(lpparam.packageName)) {
            try {
                Class<?> aodPluginMgrClass = XposedHelpers.findClassIfExists("com.oplusos.systemui.aod.plugin.AODPluginManager", lpparam.classLoader);
                if (aodPluginMgrClass != null) {
                    XposedHelpers.findAndHookMethod(aodPluginMgrClass, "initForeignPackage", String.class, String.class, Context.class, new XC_MethodHook() {
                        @Override
                        protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                            try {
                                Object fp = XposedHelpers.getObjectField(param.thisObject, "mForeignPackage");
                                if (fp != null) {
                                    Context ctx = (Context) XposedHelpers.callMethod(fp, "getContext");
                                    if (ctx != null && ctx.getClassLoader() != null) {
                                        hookAllKeyguardViews(ctx.getClassLoader());
                                    }
                                }
                            } catch (Throwable t) {
                                XposedBridge.log("[FontHook] Error in AODPluginManager.initForeignPackage: " + t);
                            }
                        }
                    });
                }
            } catch (Throwable ignored) {
            }
        }
    }

    private static final String[] RU_MONTHS_CAPITALIZED = {
        // Full genitive & nominative & prepositional (longer forms first)
        "Сентября", "Сентябрь", "Сентябре", "СЕНТЯБРЯ", "СЕНТЯБРЬ", "СЕНТЯБРЕ",
        "Февраля", "Февраль", "Феврале", "ФЕВРАЛЯ", "ФЕВРАЛЬ", "ФЕВРАЛЕ",
        "Октября", "Октябрь", "Октябре", "ОКТЯБРЯ", "ОКТЯБРЬ", "ОКТЯБРЕ",
        "Декабря", "Декабрь", "Декабре", "ДЕКАБРЯ", "ДЕКАБРЬ", "ДЕКАБРЕ",
        "Января", "Январь", "Январе", "ЯНВАРЯ", "ЯНВАРЬ", "ЯНВАРЕ",
        "Августа", "Август", "Августе", "АВГУСТА", "АВГУСТ", "АВГУСТЕ",
        "Апреля", "Апрель", "Апреле", "АПРЕЛЯ", "АПРЕЛЬ", "АПРЕЛЕ",
        "Ноября", "Ноябрь", "Ноябре", "НОЯБРЯ", "НОЯБРЬ", "НОЯБРЕ",
        "Июня", "Июнь", "Июне", "ИЮНЯ", "ИЮНЬ", "ИЮНЕ",
        "Июля", "Июль", "Июле", "ИЮЛЯ", "ИЮЛЬ", "ИЮЛЕ",
        "Марта", "Март", "Марте", "МАРТА", "МАРТ", "МАРТЕ",
        "Мая", "Май", "Мае", "МАЯ", "МАЙ", "МАЕ",
        // Abbreviations with dot
        "Сент.", "Февр.", "Нояб.", "Янв.", "Авг.", "Апр.", "Окт.", "Дек.", "Июн.", "Июл.", "Мар.",
        "СЕНТ.", "ФЕВР.", "НОЯБ.", "ЯНВ.", "АВГ.", "АПР.", "ОКТ.", "ДЕК.", "ИЮН.", "ИЮЛ.", "МАР.",
        // Abbreviations without dot (longer first)
        "Сент", "Февр", "Нояб", "СЕНТ", "ФЕВР", "НОЯБ",
        "Янв", "Фев", "Мар", "Апр", "Июн", "Июл", "Авг", "Сен", "Окт", "Ноя", "Дек",
        "ЯНВ", "ФЕВ", "МАР", "АПР", "ИЮН", "ИЮЛ", "АВГ", "СЕН", "ОКТ", "НОЯ", "ДЕК"
    };

    private static final String[] RU_DAYS_CAPITALIZED = {
        "Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье",
        "ПОНЕДЕЛЬНИК", "ВТОРНИК", "СРЕДА", "ЧЕТВЕРГ", "ПЯТНИЦА", "СУББОТА", "ВОСКРЕСЕНЬЕ",
        "Пон.", "Втор.", "Ср.", "Четв.", "Пятн.", "Суб.", "Воскр.", "Вс.",
        "Пн.", "Вт.", "Ср.", "Чт.", "Пт.", "Сб.", "Вс.",
        "Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"
    };

    public static String lowercaseRussianDates(String text) {
        if (text == null || text.isEmpty()) return text;
        String result = text;
        for (String cap : RU_MONTHS_CAPITALIZED) {
            if (result.contains(cap)) {
                result = result.replace(cap, cap.toLowerCase(Locale.ROOT));
            }
        }
        for (String cap : RU_DAYS_CAPITALIZED) {
            if (result.contains(cap)) {
                result = result.replace(cap, cap.toLowerCase(Locale.ROOT));
            }
        }
        return result;
    }

    private void hookOpKeyguardStrokeTextViewClass(Class<?> clazz) {
        if (clazz == null || !sHookedStrokeTextViews.add(clazz)) {
            return;
        }
        try {
            XposedHelpers.findAndHookMethod(
                clazz,
                "setText",
                CharSequence.class,
                TextView.BufferType.class,
                new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args[0] != null) {
                            String s = param.args[0].toString();
                            String formatted = lowercaseRussianDates(s);
                            if (!s.equals(formatted)) {
                                param.args[0] = formatted;
                            }
                        }
                    }
                }
            );
            XposedBridge.log("[FontHook] Successfully hooked setText on: " + clazz.getName());
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed hookOpKeyguardStrokeTextViewClass for " + clazz.getName() + ": " + t);
        }
    }

    private void hookSettingsClockPreference(ClassLoader cl) {
        if (cl == null) return;
        try {
            Class<?> ctrlClass = XposedHelpers.findClassIfExists(
                "com.oplus.settings.feature.notification.controller.RmStatusbarClockPreferenceController",
                cl
            );
            if (ctrlClass != null) {
                XposedHelpers.findAndHookMethod(
                    ctrlClass,
                    "getAvailabilityStatus",
                    new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                            // 0 = AVAILABLE (exposes status_bar_time_format toggle in Settings)
                            return 0;
                        }
                    }
                );
                XposedBridge.log("[FontHook] Hooked RmStatusbarClockPreferenceController.getAvailabilityStatus -> AVAILABLE");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Error hooking RmStatusbarClockPreferenceController: " + t);
        }
    }

    private static final Pattern RU_CORRUPTED_MONTH_PATTERN =
        Pattern.compile("нояб(?:ря){2,}", Pattern.CASE_INSENSITIVE);

    private static final Pattern RU_MONTH_ABBR_PATTERN =
        Pattern.compile("(?<![a-zA-Zа-яёА-ЯЁ])(янв|февр|фев|мар|март|апр|май|июн|июл|авг|сент|сен|окт|нояб|ноя|дек)\\.?(?![a-zA-Zа-яёА-ЯЁ])", Pattern.CASE_INSENSITIVE);

    public static String expandRussianMonth(String text) {
        if (text == null || text.isEmpty()) return text;
        if (text.contains("ноябряря")) {
            text = RU_CORRUPTED_MONTH_PATTERN.matcher(text).replaceAll("ноября");
        }
        Matcher m = RU_MONTH_ABBR_PATTERN.matcher(text);
        if (!m.find()) return text;
        StringBuffer sb = new StringBuffer();
        do {
            String k = m.group(1).toLowerCase(Locale.ROOT);
            String full;
            switch (k) {
                case "янв": full = "января"; break;
                case "февр": case "фев": full = "февраля"; break;
                case "мар": case "март": full = "марта"; break;
                case "апр": full = "апреля"; break;
                case "май": full = "мая"; break;
                case "июн": full = "июня"; break;
                case "июл": full = "июля"; break;
                case "авг": full = "августа"; break;
                case "сент": case "сен": full = "сентября"; break;
                case "окт": full = "октября"; break;
                case "нояб": case "ноя": full = "ноября"; break;
                case "дек": full = "декабря"; break;
                default: full = k; break;
            }
            m.appendReplacement(sb, Matcher.quoteReplacement(full));
        } while (m.find());
        m.appendTail(sb);
        return sb.toString();
    }

    private void hookOnePlusWidget(ClassLoader cl) {
        if (cl == null) return;
        try {
            XposedHelpers.findAndHookMethod(
                SpannableStringBuilder.class,
                "setSpan",
                Object.class,
                int.class,
                int.class,
                int.class,
                new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args[0] instanceof ForegroundColorSpan) {
                            ForegroundColorSpan span = (ForegroundColorSpan) param.args[0];
                            int color = span.getForegroundColor();
                            int r = (color >> 16) & 0xFF;
                            int g = (color >> 8) & 0xFF;
                            int b = color & 0xFF;
                            if (color == -65536 || (r > 180 && g < 70 && b < 70)) {
                                param.setResult(param.thisObject); // Strip red span
                            }
                        }
                    }
                }
            );
            XposedBridge.log("[FontHook] Hooked net.oneplus.widget setSpan to strip red ForegroundColorSpan");
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Error hooking net.oneplus.widget setSpan: " + t);
        }
    }

    private void hookDeskClock(ClassLoader cl) {
        if (cl == null) return;
        try {
            Class<?> sClass = XposedHelpers.findClassIfExists("y4.s", cl);
            if (sClass != null) {
                XposedHelpers.findAndHookMethod(sClass, "b", XC_MethodReplacement.returnConstant(Boolean.FALSE));
                XposedBridge.log("[FontHook] Hooked y4.s.b() -> false in com.oneplus.deskclock");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Error hooking y4.s in com.oneplus.deskclock: " + t);
        }

        try {
            Class<?> cClass = XposedHelpers.findClassIfExists("l0.c", cl);
            if (cClass != null) {
                XposedHelpers.findAndHookMethod(cClass, "U", RemoteViews.class, boolean.class, new XC_MethodHook() {
                    @Override
                    protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                        RemoteViews rv = (RemoteViews) param.args[0];
                        if (rv == null) return;
                        Context ctx = (Context) XposedHelpers.callMethod(param.thisObject, "f");
                        if (ctx == null) return;
                        DisplayMetrics dm = ctx.getResources().getDisplayMetrics();
                        float sz70dp = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, 70f, dm);
                        float sz24dp = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, 24f, dm);
                        int idHour = ctx.getResources().getIdentifier("local_hour_txt", "id", "com.oneplus.deskclock");
                        int idMin = ctx.getResources().getIdentifier("local_minutes_txt", "id", "com.oneplus.deskclock");
                        int idColon = ctx.getResources().getIdentifier("local_colon_txt", "id", "com.oneplus.deskclock");
                        int idDate = ctx.getResources().getIdentifier("local_date_info_txt", "id", "com.oneplus.deskclock");
                        if (idHour != 0) {
                            rv.setTextViewTextSize(idHour, TypedValue.COMPLEX_UNIT_PX, sz70dp);
                            rv.setTextColor(idHour, 0xFFFFFFFF);
                        }
                        if (idMin != 0) {
                            rv.setTextViewTextSize(idMin, TypedValue.COMPLEX_UNIT_PX, sz70dp);
                            rv.setTextColor(idMin, 0xFFFFFFFF);
                        }
                        if (idColon != 0) {
                            rv.setTextViewTextSize(idColon, TypedValue.COMPLEX_UNIT_PX, sz70dp);
                            rv.setTextViewText(idColon, "\u200e∶");
                            rv.setTextColor(idColon, 0xFFFFFFFF);
                        }
                        if (idDate != 0) {
                            rv.setTextViewTextSize(idDate, TypedValue.COMPLEX_UNIT_PX, sz24dp);
                        }
                    }
                });
                XposedBridge.log("[FontHook] Hooked l0.c.U in com.oneplus.deskclock");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Error hooking l0.c.U in com.oneplus.deskclock: " + t);
        }

        try {
            Class<?> aClass = XposedHelpers.findClassIfExists("l0.a", cl);
            if (aClass != null) {
                XposedHelpers.findAndHookMethod(aClass, "P", RemoteViews.class, int.class, CharSequence.class, new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        param.args[2] = "d MMMM";
                    }
                });
                XposedBridge.log("[FontHook] Hooked l0.a.P in com.oneplus.deskclock");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Error hooking l0.a.P in com.oneplus.deskclock: " + t);
        }
    }

    private void hookDateView(ClassLoader cl) {
        try {
            Class<?> dateViewClass = XposedHelpers.findClassIfExists("com.android.systemui.statusbar.policy.DateView", cl);
            if (dateViewClass != null) {
                XposedHelpers.findAndHookMethod(dateViewClass, "updateClock", new XC_MethodHook() {
                    @Override
                    protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                        TextView tv = (TextView) param.thisObject;
                        CharSequence cur = tv.getText();
                        if (cur != null && cur.length() > 0) {
                            String orig = cur.toString();
                            String fixed = lowercaseRussianDates(orig);
                            if (!orig.equals(fixed)) {
                                tv.setText(fixed);
                                try {
                                    XposedHelpers.setObjectField(param.thisObject, "mLastText", fixed);
                                } catch (Throwable ignored) {
                                }
                            }
                        }
                    }
                });
                XposedBridge.log("[FontHook] Hooked DateView.updateClock successfully");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Error hooking DateView: " + t);
        }
    }

    private static void applyStatClockSeconds(TextView tv) {
        if (tv == null) return;
        try {
            int val = Settings.Secure.getInt(tv.getContext().getContentResolver(), "clock_seconds", 0);
            boolean showSeconds = (val == 1);
            if (val == 2) {
                // Option 2: Do not show
                XposedHelpers.setBooleanField(tv, "mClockVisibleByTuner", false);
                XposedHelpers.callMethod(tv, "setShowSecondsAndUpdate", false);
                tv.setVisibility(View.GONE);
            } else if (val == 1) {
                // Option 1: Show hours, minutes, seconds
                XposedHelpers.setBooleanField(tv, "mClockVisibleByTuner", true);
                XposedHelpers.callMethod(tv, "setShowSecondsAndUpdate", true);
                tv.setVisibility(View.VISIBLE);
            } else {
                // Option 0: Show hours and minutes
                XposedHelpers.setBooleanField(tv, "mClockVisibleByTuner", true);
                XposedHelpers.callMethod(tv, "setShowSecondsAndUpdate", false);
                tv.setVisibility(View.VISIBLE);
            }
            try {
                XposedHelpers.setBooleanField(tv, "showDark", true);
                XposedHelpers.setObjectField(tv, "mClockFormatString", null);
                XposedHelpers.callMethod(tv, "updateClock");
            } catch (Throwable ignored) {}
            try {
                int nonAdaptedColor = XposedHelpers.getIntField(tv, "mNonAdaptedColor");
                if (nonAdaptedColor != 0 && tv.getCurrentTextColor() != nonAdaptedColor) {
                    tv.setTextColor(nonAdaptedColor);
                }
            } catch (Throwable ignored) {}
            tv.setFontFeatureSettings("'tnum' 1");
            int gapPx = (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, 7f, tv.getResources().getDisplayMetrics());
            tv.setPaddingRelative(tv.getPaddingStart(), tv.getPaddingTop(), gapPx, tv.getPaddingBottom());
            lockClockWidth(tv, showSeconds);
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] applyStatClockSeconds error: " + t);
        }
    }

    private void hookStatClock(ClassLoader cl) {
        if (cl == null) return;
        try {
            Class<?> statClockClass = XposedHelpers.findClassIfExists(
                "com.oplusos.systemui.statusbar.widget.StatClock",
                cl
            );
            if (statClockClass != null) {
                // 1. onAttachedToWindow: register ContentObserver & apply initial state
                XposedHelpers.findAndHookMethod(
                    statClockClass,
                    "onAttachedToWindow",
                    new XC_MethodHook() {
                        @Override
                        protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                            try {
                                XposedHelpers.setBooleanField(param.thisObject, "showDark", true);
                            } catch (Throwable ignored) {}
                        }

                        @Override
                        protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                            final TextView tv = (TextView) param.thisObject;
                            synchronized (sClockObservers) {
                                if (!sClockObservers.containsKey(tv)) {
                                    ContentObserver obs = new SafeStatClockObserver(new Handler(Looper.getMainLooper()), tv);
                                    try {
                                        tv.getContext().getContentResolver().registerContentObserver(
                                            Settings.Secure.getUriFor("clock_seconds"),
                                            false,
                                            obs
                                        );
                                        sClockObservers.put(tv, obs);
                                    } catch (Throwable t) {
                                        XposedBridge.log("[FontHook] Error registering ContentObserver for StatClock: " + t);
                                    }
                                }
                            }
                            applyStatClockSeconds(tv);
                        }
                    }
                );

                // 2. onDetachedFromWindow: unregister ContentObserver
                XposedHelpers.findAndHookMethod(
                    statClockClass,
                    "onDetachedFromWindow",
                    new XC_MethodHook() {
                        @Override
                        protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                            final TextView tv = (TextView) param.thisObject;
                            synchronized (sClockObservers) {
                                ContentObserver obs = sClockObservers.remove(tv);
                                if (obs != null) {
                                    try {
                                        tv.getContext().getContentResolver().unregisterContentObserver(obs);
                                    } catch (Throwable ignored) {}
                                }
                            }
                        }
                    }
                );

                // 3. onTuningChanged: intercept clock_seconds
                XposedHelpers.findAndHookMethod(
                    statClockClass,
                    "onTuningChanged",
                    String.class,
                    String.class,
                    new XC_MethodHook() {
                        @Override
                        protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                            if ("clock_seconds".equals(param.args[0])) {
                                applyStatClockSeconds((TextView) param.thisObject);
                                param.setResult(null); // Fully handled
                            }
                        }
                    }
                );

                // 4. shouldBeVisible: if mClockVisibleByTuner is false, do not show
                XposedHelpers.findAndHookMethod(
                    statClockClass,
                    "shouldBeVisible",
                    new XC_MethodHook() {
                        @Override
                        protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                            try {
                                boolean visibleByTuner = XposedHelpers.getBooleanField(param.thisObject, "mClockVisibleByTuner");
                                if (!visibleByTuner) {
                                    param.setResult(false);
                                }
                            } catch (Throwable ignored) {}
                        }
                    }
                );

                // 5. setVisibility: if mClockVisibleByTuner is false, keep GONE
                XposedHelpers.findAndHookMethod(
                    statClockClass,
                    "setVisibility",
                    int.class,
                    new XC_MethodHook() {
                        @Override
                        protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                            try {
                                boolean visibleByTuner = XposedHelpers.getBooleanField(param.thisObject, "mClockVisibleByTuner");
                                int visibility = (Integer) param.args[0];
                                if (!visibleByTuner && visibility == View.VISIBLE) {
                                    param.args[0] = View.GONE;
                                }
                            } catch (Throwable ignored) {}
                        }
                    }
                );

                // 6. Re-measure the locked width after font scale / display size changes
                try {
                    XposedHelpers.findAndHookMethod(
                        statClockClass,
                        "onConfigurationChanged",
                        android.content.res.Configuration.class,
                        new XC_MethodHook() {
                            @Override
                            protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                                final TextView tv = (TextView) param.thisObject;
                                tv.post(new Runnable() {
                                    @Override
                                    public void run() {
                                        int val = Settings.Secure.getInt(tv.getContext().getContentResolver(), "clock_seconds", 0);
                                        lockClockWidth(tv, val == 1);
                                    }
                                });
                            }
                        }
                    );
                } catch (Throwable t) {
                    XposedBridge.log("[FontHook] StatClock.onConfigurationChanged hook failed: " + t);
                }
                // 7. updateMinWidth: override native stock math with worst-case proportional Geist width
                try {
                    XposedHelpers.findAndHookMethod(
                        statClockClass,
                        "updateMinWidth",
                        new XC_MethodReplacement() {
                            @Override
                            protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                                TextView tv = (TextView) param.thisObject;
                                if (tv == null) return null;
                                try {
                                    tv.setFontFeatureSettings("'tnum' 1");
                                    int val = Settings.Secure.getInt(tv.getContext().getContentResolver(), "clock_seconds", 0);
                                    boolean showSeconds = (val == 1);
                                    int fixedWidth = calculateClockWidth(tv, showSeconds);
                                    if (fixedWidth > 0 && tv.getMinimumWidth() != fixedWidth) {
                                        tv.setMinimumWidth(fixedWidth);
                                    }
                                } catch (Throwable t) {
                                    XposedBridge.log("[FontHook] StatClock.updateMinWidth hook error: " + t);
                                }
                                return null;
                            }
                        }
                    );
                } catch (Throwable t) {
                    XposedBridge.log("[FontHook] StatClock.updateMinWidth hook failed: " + t);
                }

                XposedBridge.log("[FontHook] Hooked StatClock successfully");
            }

            Class<?> clockClass = XposedHelpers.findClassIfExists("com.android.systemui.statusbar.policy.Clock", cl);
            if (clockClass != null) {
                XposedHelpers.findAndHookMethod(
                    clockClass,
                    "onDarkChanged",
                    ArrayList.class,
                    float.class,
                    int.class,
                    new XC_MethodHook() {
                        @Override
                        protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                            TextView tv = (TextView) param.thisObject;
                            if (tv == null) return;
                            ArrayList<?> areas = (ArrayList<?>) param.args[0];
                            int tint = (Integer) param.args[2];
                            try {
                                Class<?> dispatcherClass = XposedHelpers.findClassIfExists(
                                    "com.android.systemui.plugins.DarkIconDispatcher",
                                    tv.getContext().getClassLoader()
                                );
                                int targetTint;
                                if (dispatcherClass != null) {
                                    targetTint = (Integer) XposedHelpers.callStaticMethod(
                                        dispatcherClass,
                                        "getTint",
                                        areas,
                                        tv,
                                        tint
                                    );
                                } else {
                                    targetTint = tint;
                                }
                                tv.setTextColor(targetTint);
                                XposedHelpers.setIntField(tv, "mNonAdaptedColor", targetTint);
                            } catch (Throwable t) {
                                tv.setTextColor(tint);
                            }
                        }
                    }
                );
                XposedBridge.log("[FontHook] Hooked Clock.onDarkChanged successfully");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Error hooking StatClock: " + t);
        }
    }

    private static void applyQSClockSeconds(TextView tv) {
        if (tv == null) return;
        try {
            int val = Settings.Secure.getInt(tv.getContext().getContentResolver(), "clock_seconds", 0);
            boolean showSeconds = (val == 1);
            XposedHelpers.callMethod(tv, "setShowSecondsAndUpdate", showSeconds);
            try {
                XposedHelpers.setObjectField(tv, "mClockFormatString", null);
                XposedHelpers.callMethod(tv, "updateClock");
            } catch (Throwable ignored) {}
            lockClockWidth(tv, showSeconds);
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] applyQSClockSeconds error: " + t);
        }
    }

    private void hookOplusQSClock(ClassLoader cl) {
        if (cl == null) return;
        try {
            Class<?> qsClockClass = XposedHelpers.findClassIfExists("com.oplusos.systemui.qs.widget.OplusQSClock", cl);
            if (qsClockClass != null) {
                // 1. On attach: register ContentObserver & apply seconds state
                XposedHelpers.findAndHookMethod(
                    qsClockClass,
                    "onAttachedToWindow",
                    new XC_MethodHook() {
                        @Override
                        protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                            final TextView tv = (TextView) param.thisObject;
                            synchronized (sClockObservers) {
                                if (!sClockObservers.containsKey(tv)) {
                                    ContentObserver obs = new SafeQSClockObserver(new Handler(Looper.getMainLooper()), tv);
                                    try {
                                        tv.getContext().getContentResolver().registerContentObserver(
                                            Settings.Secure.getUriFor("clock_seconds"),
                                            false,
                                            obs
                                        );
                                        sClockObservers.put(tv, obs);
                                    } catch (Throwable t) {
                                        XposedBridge.log("[FontHook] Error registering ContentObserver for QSClock: " + t);
                                    }
                                }
                            }
                            applyQSClockSeconds(tv);
                        }
                    }
                );

                // 2. On detach: unregister ContentObserver
                XposedHelpers.findAndHookMethod(
                    qsClockClass,
                    "onDetachedFromWindow",
                    new XC_MethodHook() {
                        @Override
                        protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                            final TextView tv = (TextView) param.thisObject;
                            synchronized (sClockObservers) {
                                ContentObserver obs = sClockObservers.remove(tv);
                                if (obs != null) {
                                    try {
                                        tv.getContext().getContentResolver().unregisterContentObserver(obs);
                                    } catch (Throwable ignored) {}
                                }
                            }
                        }
                    }
                );

                // 3. Lock width on onFinishInflate
                XposedHelpers.findAndHookMethod(
                    qsClockClass,
                    "onFinishInflate",
                    new XC_MethodHook() {
                        @Override
                        protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                            TextView tv = (TextView) param.thisObject;
                            int val = Settings.Secure.getInt(tv.getContext().getContentResolver(), "clock_seconds", 0);
                            boolean showSeconds = (val == 1);
                            lockClockWidth(tv, showSeconds);
                        }
                    }
                );

                // 4. Handle onTuningChanged for clock_seconds dynamically
                XposedHelpers.findAndHookMethod(
                    qsClockClass,
                    "onTuningChanged",
                    String.class,
                    String.class,
                    new XC_MethodHook() {
                        @Override
                        protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                            if ("clock_seconds".equals(param.args[0])) {
                                applyQSClockSeconds((TextView) param.thisObject);
                                param.setResult(null); // Suppress stock hardcoded setShowSecondsAndUpdate(false)
                            }
                        }
                    }
                );

                // 5. Update width when font size updates
                try {
                    XposedHelpers.findAndHookMethod(
                        qsClockClass,
                        "updateFontSize",
                        new XC_MethodHook() {
                            @Override
                            protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                                TextView tv = (TextView) param.thisObject;
                                int val = Settings.Secure.getInt(tv.getContext().getContentResolver(), "clock_seconds", 0);
                                boolean showSeconds = (val == 1);
                                lockClockWidth(tv, showSeconds);
                            }
                        }
                    );
                } catch (Throwable ignored) {}

                XposedBridge.log("[FontHook] Hooked OplusQSClock successfully");
            }

            // 6. Hook BaseClockExt.setTextWithRedOneStyle:
            // Symmetrically format all colons as centered ratio colon \u200e∶
            // AND strip ForegroundColorSpan completely so '1' has the exact same color and brightness as all other digits!
            Class<?> baseClockExtClass = XposedHelpers.findClassIfExists("com.oplusos.systemui.ext.BaseClockExt", cl);
            if (baseClockExtClass != null) {
                XposedHelpers.findAndHookMethod(
                    baseClockExtClass,
                    "setTextWithRedOneStyle",
                    TextView.class,
                    CharSequence.class,
                    new XC_MethodHook() {
                        @Override
                        protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                            TextView view = (TextView) param.args[0];
                            CharSequence cs = (CharSequence) param.args[1];
                            if (view == null || cs == null) return;
                            String text = cs.toString().replace(":", "\u200e∶");
                            view.setText(text);

                            try {
                                int nonAdaptedColor = XposedHelpers.getIntField(view, "mNonAdaptedColor");
                                if (nonAdaptedColor != 0 && view.getCurrentTextColor() != nonAdaptedColor) {
                                    view.setTextColor(nonAdaptedColor);
                                }
                            } catch (Throwable ignored) {}

                            boolean isDateTimePanel = false;
                            try {
                                isDateTimePanel = XposedHelpers.getBooleanField(param.thisObject, "mIsDateTimePanel");
                            } catch (Throwable ignored) {}
                            param.setResult(Boolean.valueOf(isDateTimePanel));
                        }
                    }
                );
                XposedBridge.log("[FontHook] Hooked BaseClockExt.setTextWithRedOneStyle successfully");
            }

            // 7. Hook OplusQSFooterImpl for perfect alignment in collapsed and expanded modes
            Class<?> qsFooterClass = XposedHelpers.findClassIfExists("com.oplusos.systemui.qs.OplusQSFooterImpl", cl);
            if (qsFooterClass != null) {
                XposedHelpers.findAndHookMethod(
                    qsFooterClass,
                    "updateQsDateView",
                    new XC_MethodHook() {
                        @Override
                        protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                            try {
                                Object tmpConstraintSet = XposedHelpers.getObjectField(param.thisObject, "mTmpConstraintSet");
                                View qsDateView = (View) XposedHelpers.getObjectField(param.thisObject, "mQsDateView");
                                if (tmpConstraintSet != null && qsDateView != null) {
                                    XposedHelpers.callMethod(tmpConstraintSet, "constrainWidth", qsDateView.getId(), ViewGroup.LayoutParams.WRAP_CONTENT);
                                }
                            } catch (Throwable t) {
                                XposedBridge.log("[FontHook] OplusQSFooterImpl.updateQsDateView hook error: " + t);
                            }
                        }
                    }
                );

                XposedHelpers.findAndHookMethod(
                    qsFooterClass,
                    "bindPortAndFoldAnimator",
                    new XC_MethodHook() {
                        @Override
                        protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                            try {
                                TextView clockView = (TextView) XposedHelpers.getObjectField(param.thisObject, "mClockView");
                                View dateView = (View) XposedHelpers.getObjectField(param.thisObject, "mQsDateView");
                                if (clockView == null || dateView == null) return;

                                Context ctx = clockView.getContext();
                                Resources res = ctx.getResources();
                                int marginStartId = res.getIdentifier("qs_footer_date_margin_start", "dimen", "com.android.systemui");
                                float marginStart = (marginStartId != 0) ? res.getDimension(marginStartId) : TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, 10f, res.getDisplayMetrics());

                                int val = Settings.Secure.getInt(ctx.getContentResolver(), "clock_seconds", 0);
                                boolean showSeconds = (val == 1);
                                int clockWidth = calculateClockWidth(clockView, showSeconds);
                                if (clockWidth <= 0) clockWidth = clockView.getWidth();

                                boolean isRtl = clockView.getLayoutDirection() == View.LAYOUT_DIRECTION_RTL;
                                float targetTranslationX = isRtl ? (clockWidth + marginStart) : -(clockWidth + marginStart);

                                Class<?> interpolatorsClass = XposedHelpers.findClassIfExists("com.android.systemui.Interpolators", cl);
                                Object dateXInterpolator = XposedHelpers.getStaticObjectField(interpolatorsClass, "DATE_X_EXPAND");

                                Class<?> builderClass = XposedHelpers.findClassIfExists("com.android.systemui.qs.TouchAnimator$Builder", cl);
                                Object builder = builderClass.newInstance();
                                XposedHelpers.callMethod(builder, "addFloat", dateView, "translationX", new float[] { 0f, targetTranslationX });
                                XposedHelpers.callMethod(builder, "setInterpolator", dateXInterpolator);
                                Object animator = XposedHelpers.callMethod(builder, "build");

                                XposedHelpers.setObjectField(param.thisObject, "mDateXExpandTranslationAnimator", animator);
                                XposedBridge.log("[FontHook] Rebuilt mDateXExpandTranslationAnimator with aligned targetTranslationX=" + targetTranslationX);
                            } catch (Throwable t) {
                                XposedBridge.log("[FontHook] bindPortAndFoldAnimator hook error: " + t);
                            }
                        }
                    }
                );

                XposedHelpers.findAndHookMethod(
                    qsFooterClass,
                    "updateExpand",
                    float.class,
                    new XC_MethodHook() {
                        @Override
                        protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                            try {
                                float expansion = (Float) param.args[0];
                                if (expansion >= 0.999f) {
                                    View clockView = (View) XposedHelpers.getObjectField(param.thisObject, "mClockView");
                                    View dateView = (View) XposedHelpers.getObjectField(param.thisObject, "mQsDateView");
                                    if (clockView != null && dateView != null && clockView.getWidth() > 0) {
                                        boolean isRtl = clockView.getLayoutDirection() == View.LAYOUT_DIRECTION_RTL;
                                        float exactDiff = isRtl ? (clockView.getLeft() - dateView.getLeft()) : -(dateView.getLeft() - clockView.getLeft());
                                        if (dateView.getTranslationX() != exactDiff) {
                                            dateView.setTranslationX(exactDiff);
                                        }
                                    }
                                }
                            } catch (Throwable ignored) {}
                        }
                    }
                );
                XposedBridge.log("[FontHook] Hooked OplusQSFooterImpl successfully");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Error hooking OplusQSClock: " + t);
        }

        // Also hook OplusQSDateView for multilingual short weekday, day, full month and unconstrained width
        try {
            Class<?> qsDateViewClass = XposedHelpers.findClassIfExists("com.oplusos.systemui.qs.widget.OplusQSDateView", cl);
            if (qsDateViewClass != null) {
                XposedHelpers.findAndHookMethod(
                    qsDateViewClass,
                    "onAttachedToWindow",
                    new XC_MethodHook() {
                        @Override
                        protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                            TextView tv = (TextView) param.thisObject;
                            tv.setMaxWidth(Integer.MAX_VALUE);
                            tv.setEllipsize(null);
                            try {
                                XposedHelpers.setObjectField(param.thisObject, "mMaxWidth", Float.valueOf(Float.MAX_VALUE));
                            } catch (Throwable ignored) {}
                            ViewGroup.LayoutParams lp = tv.getLayoutParams();
                            if (lp != null && lp.width != ViewGroup.LayoutParams.WRAP_CONTENT) {
                                lp.width = ViewGroup.LayoutParams.WRAP_CONTENT;
                                tv.setLayoutParams(lp);
                            }
                        }
                    }
                );

                XposedHelpers.findAndHookMethod(
                    qsDateViewClass,
                    "updateClock",
                    new XC_MethodHook() {
                        @Override
                        protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                            TextView tv = (TextView) param.thisObject;
                            tv.setMaxWidth(Integer.MAX_VALUE);
                            tv.setEllipsize(null);
                            try {
                                XposedHelpers.setObjectField(param.thisObject, "mMaxWidth", Float.valueOf(Float.MAX_VALUE));
                            } catch (Throwable ignored) {}
                            try {
                                Locale locale = Locale.getDefault();
                                android.icu.text.DateFormat df = android.icu.text.DateFormat.getInstanceForSkeleton("EdMMMM", locale);
                                df.setContext(android.icu.text.DisplayContext.CAPITALIZATION_FOR_STANDALONE);
                                String dateStr = df.format(new java.util.Date());
                                String formatted = expandRussianMonth(lowercaseRussianDates(dateStr));
                                tv.setText(formatted);
                                try {
                                    XposedHelpers.setObjectField(param.thisObject, "mLastText", formatted);
                                } catch (Throwable ignored) {}
                            } catch (Throwable t) {
                                CharSequence cur = tv.getText();
                                if (cur != null && cur.length() > 0) {
                                    String orig = cur.toString();
                                    String fixed = expandRussianMonth(lowercaseRussianDates(orig));
                                    if (!orig.equals(fixed)) {
                                        tv.setText(fixed);
                                        try {
                                            XposedHelpers.setObjectField(param.thisObject, "mLastText", fixed);
                                        } catch (Throwable ignored) {}
                                    }
                                }
                            }
                        }
                    }
                );
                XposedBridge.log("[FontHook] Hooked OplusQSDateView successfully");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Error hooking OplusQSDateView: " + t);
        }
    }

    private static int calculateClockWidth(TextView tv, boolean showSeconds) {
        if (tv == null) return 0;
        try {
            TextPaint paint = tv.getPaint();
            if (paint == null) return 0;
            // Proportional mode (no tnum): '0' is the widest digit (663 font units in Geist,
            // strictly wider than '8' at 604 and '1' at 387).
            // Measuring with all zeros produces the worst-case maximum bounding width.
            String sample = showSeconds ? "00\u200e∶00\u200e∶00" : "00\u200e∶00";
            String sampleStd = showSeconds ? "00:00:00" : "00:00";
            float w = Math.max(paint.measureText(sample), paint.measureText(sampleStd));
            if (!android.text.format.DateFormat.is24HourFormat(tv.getContext())) {
                // 12h mode may append an AM/PM marker: reserve room for the widest one
                float marker = 0f;
                for (String ap : new java.text.DateFormatSymbols().getAmPmStrings()) {
                    marker = Math.max(marker, paint.measureText(" " + ap));
                }
                w += marker;
            }
            int pad = tv.getPaddingLeft() + tv.getPaddingRight();
            return (int) Math.ceil(w) + pad;
        } catch (Throwable t) {
            return 0;
        }
    }

    private static void lockClockWidth(TextView tv, boolean showSeconds) {
        if (tv == null) return;
        try {
            tv.setFontFeatureSettings("'tnum' 1");
            int fixedWidth = calculateClockWidth(tv, showSeconds);
            if (fixedWidth > 0) {
                tv.setMinimumWidth(fixedWidth);
                ViewGroup.LayoutParams lp = tv.getLayoutParams();
                if (lp != null && lp.width != fixedWidth) {
                    lp.width = fixedWidth;
                    tv.setLayoutParams(lp);
                }
            }
            tv.requestLayout();
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] lockClockWidth error: " + t);
        }
    }

    private void applyKeyguardClockHierarchy(Object targetView, String source) {
        if (targetView == null) return;
        try {
            boolean isAod = targetView.getClass().getName().contains("egview");
            if (isAod && targetView instanceof ViewGroup) {
                ViewGroup aodRoot = (ViewGroup) targetView;
                aodRoot.setClipChildren(false);
                aodRoot.setClipToPadding(false);
                ViewParent vp = aodRoot.getParent();
                if (vp instanceof ViewGroup) {
                    ((ViewGroup) vp).setClipChildren(false);
                    ((ViewGroup) vp).setClipToPadding(false);
                }
            }

            TextView tvDayOfWeek = (TextView) XposedHelpers.getObjectField(targetView, "mTextViewDateOfWeekLineOne");
            TextView tvTime = (TextView) XposedHelpers.getObjectField(targetView, "mTextViewTimeLineTwo");
            TextView tvDate = (TextView) XposedHelpers.getObjectField(targetView, "mTextViewDateLineThree");

            if (tvTime != null) {
                // Primary clock digits:
                // AOD: Geist Bold 700, 48.0dp (fits within AOD layout budget without clipping), soft zinc-200 off-white 0xfff4f4f5
                // Lockscreen: Geist Black 900, 78.0dp (retains stock contrast and color)
                int timeWeight = isAod ? 700 : 900;
                float timeSizeDp = isAod ? 48.0f : 78.0f;
                tvTime.setTypeface(getGeistTypeface(timeWeight));
                tvTime.setFontVariationSettings("'wght' " + timeWeight);
                tvTime.setFontFeatureSettings(null);
                tvTime.setSingleLine(true);
                tvTime.setMaxLines(1);
                tvTime.setIncludeFontPadding(false);
                tvTime.setPadding(0, 0, 0, 0);
                tvTime.setAutoSizeTextTypeWithDefaults(TextView.AUTO_SIZE_TEXT_TYPE_NONE);
                tvTime.setTextSize(TypedValue.COMPLEX_UNIT_DIP, timeSizeDp);
                tvTime.setLetterSpacing(0f);
                if (isAod) {
                    tvTime.setTextColor(0xfff4f4f5);
                }
                ViewGroup.LayoutParams tlp = tvTime.getLayoutParams();
                if (tlp != null) {
                    tlp.height = ViewGroup.LayoutParams.WRAP_CONTENT;
                    if (tlp instanceof ViewGroup.MarginLayoutParams) {
                        ViewGroup.MarginLayoutParams tmlp = (ViewGroup.MarginLayoutParams) tlp;
                        tmlp.setMarginEnd(0);
                    }
                    tvTime.setLayoutParams(tlp);
                }

                // Adjust timeContainer (the RelativeLayout wrapping tvTime)
                ViewParent parent = tvTime.getParent();
                if (parent instanceof ViewGroup) {
                    ViewGroup timeContainer = (ViewGroup) parent;
                    timeContainer.setMinimumHeight(0);
                    timeContainer.setClipChildren(false);
                    timeContainer.setClipToPadding(false);
                    ViewGroup.LayoutParams tclp = timeContainer.getLayoutParams();
                    if (tclp != null) {
                        tclp.height = ViewGroup.LayoutParams.WRAP_CONTENT;
                        if (tclp instanceof ViewGroup.MarginLayoutParams) {
                            ViewGroup.MarginLayoutParams tcmlp = (ViewGroup.MarginLayoutParams) tclp;
                            // AOD: subtle -2dp top margin to sit comfortably below day of week without clipping
                            // Lockscreen: -14dp negative margin to maintain tight lockscreen hierarchy
                            float negMarginDp = isAod ? -2.0f : -14.0f;
                            int negMargin = (int) TypedValue.applyDimension(
                                TypedValue.COMPLEX_UNIT_DIP, negMarginDp, tvTime.getResources().getDisplayMetrics()
                            );
                            tcmlp.topMargin = negMargin;
                            tcmlp.bottomMargin = 0;
                        }
                        timeContainer.setLayoutParams(tclp);
                    }
                }
                // Left-aligned (Gravity.START)
                tvTime.setGravity(Gravity.START | Gravity.CENTER_VERTICAL);
                tvTime.setTextAlignment(View.TEXT_ALIGNMENT_VIEW_START);
                CharSequence cur = tvTime.getText();
                if (cur != null) {
                    String s = cur.toString();
                    if (s.indexOf('\ua789') >= 0) {
                        tvTime.setText(s.replace('\ua789', ':'));
                    }
                }
            }

            if (tvDayOfWeek != null) {
                // Secondary line: Day of week
                // Strict lockscreen proportion: Day of week = 0.468x of Clock size
                // Lockscreen: 78.0dp * 0.468 = 36.5dp, weight 650
                // AOD: 48.0dp * 0.468 = 22.5dp, weight 500, Zinc-300 0xffd4d4d8
                int dowWeight = isAod ? 500 : 650;
                float dowSizeDp = isAod ? 22.5f : 36.5f;
                tvDayOfWeek.setTypeface(getGeistTypeface(dowWeight));
                tvDayOfWeek.setFontVariationSettings("'wght' " + dowWeight);
                tvDayOfWeek.setSingleLine(true);
                tvDayOfWeek.setMaxLines(1);
                tvDayOfWeek.setIncludeFontPadding(false);
                tvDayOfWeek.setPadding(0, 0, 0, 0);
                tvDayOfWeek.setAutoSizeTextTypeWithDefaults(TextView.AUTO_SIZE_TEXT_TYPE_NONE);
                tvDayOfWeek.setTextSize(TypedValue.COMPLEX_UNIT_DIP, dowSizeDp);
                if (isAod) {
                    tvDayOfWeek.setTextColor(0xffd4d4d8);
                }
                tvDayOfWeek.setAllCaps(false);
                ViewGroup.LayoutParams lp = tvDayOfWeek.getLayoutParams();
                if (lp != null) {
                    lp.height = ViewGroup.LayoutParams.WRAP_CONTENT;
                    if (lp instanceof ViewGroup.MarginLayoutParams) {
                        ViewGroup.MarginLayoutParams mlp = (ViewGroup.MarginLayoutParams) lp;
                        int marginStart = mlp.getMarginStart();
                        if (marginStart > 0) {
                            mlp.setMarginEnd(marginStart);
                        }
                        mlp.topMargin = 0;
                        mlp.bottomMargin = 0;
                    }
                    tvDayOfWeek.setLayoutParams(lp);
                }
                tvDayOfWeek.setGravity(Gravity.START | Gravity.CENTER_VERTICAL);
                tvDayOfWeek.setTextAlignment(View.TEXT_ALIGNMENT_VIEW_START);

                // Ensure lowercase day of week (matching desktop widget, e.g. "суббота")
                CharSequence dowCur = tvDayOfWeek.getText();
                if (dowCur != null && dowCur.length() > 0) {
                    String s = dowCur.toString();
                    String lower = lowercaseRussianDates(s);
                    if (!s.equals(lower)) {
                        tvDayOfWeek.setText(lower);
                    }
                }
            }

            if (tvDate != null) {
                // Tertiary line: Day of month & month with weather
                // Strict lockscreen proportion: Date = 0.333x of Clock size (exact 1/3)
                // Lockscreen: 78.0dp * 0.333 = 26.0dp, SemiBold 600
                // AOD: 48.0dp * 0.333 = 16.0dp, Medium 500, Zinc-400 0xffa1a1aa
                int dateWeight = isAod ? 500 : 600;
                float dateSizeDp = isAod ? 16.0f : 26.0f;
                tvDate.setTypeface(getGeistTypeface(dateWeight));
                tvDate.setFontVariationSettings("'wght' " + dateWeight);
                tvDate.setSingleLine(true);
                tvDate.setMaxLines(1);
                tvDate.setIncludeFontPadding(false);
                tvDate.setPadding(0, 0, 0, 0);
                tvDate.setAllCaps(false);
                tvDate.setAutoSizeTextTypeWithDefaults(TextView.AUTO_SIZE_TEXT_TYPE_NONE);
                tvDate.setTextSize(TypedValue.COMPLEX_UNIT_DIP, dateSizeDp);
                if (isAod) {
                    tvDate.setTextColor(0xffa1a1aa);
                }
                tvDate.setTag(0x7e00000b, isAod);
                ViewGroup.LayoutParams lp = tvDate.getLayoutParams();
                if (lp != null) {
                    lp.height = ViewGroup.LayoutParams.WRAP_CONTENT;
                    if (lp instanceof ViewGroup.MarginLayoutParams) {
                        ViewGroup.MarginLayoutParams mlp = (ViewGroup.MarginLayoutParams) lp;
                        float negTopMarginDp = isAod ? 2.0f : -10.0f;
                        int negTopMargin = (int) TypedValue.applyDimension(
                            TypedValue.COMPLEX_UNIT_DIP, negTopMarginDp, tvDate.getResources().getDisplayMetrics()
                        );
                        mlp.topMargin = negTopMargin;
                        mlp.bottomMargin = 0;
                    }
                    tvDate.setLayoutParams(lp);
                }
                tvDate.setGravity(Gravity.START | Gravity.CENTER_VERTICAL);
                tvDate.setTextAlignment(View.TEXT_ALIGNMENT_VIEW_START);

                // Ensure lowercase Russian date (e.g. "8 ноября") with weather on lockscreen & AOD
                CharSequence dateCur = tvDate.getText();
                if (dateCur != null && dateCur.length() > 0) {
                    String orig = dateCur.toString();
                    int dotIdx = orig.indexOf(" · ");
                    String baseDate = dotIdx >= 0 ? orig.substring(0, dotIdx).trim() : orig;
                    String fixed = lowercaseRussianDates(baseDate);
                    String weatherSummary = getCachedWeatherSummary(tvDate.getContext());
                    String target = fixed;
                    if (weatherSummary != null && !weatherSummary.isEmpty()) {
                        target = fixed + "  ·  " + weatherSummary;
                    }
                    boolean needsUpdate = !orig.equals(target) || !(tvDate.getText() instanceof Spanned);
                    Object lastAod = tvDate.getTag(0x7e00000c);
                    if ((lastAod instanceof Boolean && (Boolean) lastAod != isAod) || lastAod == null) {
                        needsUpdate = true;
                    }
                    if (needsUpdate) {
                        CharSequence formatted = formatWeatherSpannable(target, isAod);
                        tvDate.setTag(0x7e00000c, isAod);
                        tvDate.setText(formatted);
                    }
                }
                registerWeatherContentObserver(tvDate);
            }

            try {
                Field extraField = null;
                try {
                    extraField = targetView.getClass().getDeclaredField("mClockExtraTextView");
                    extraField.setAccessible(true);
                } catch (Throwable ignored) {
                }
                if (extraField != null) {
                    TextView tvExtra = (TextView) extraField.get(targetView);
                    if (tvExtra != null) {
                        // Charging / extra status line: Geist Medium 500, with balanced vertical spacing (24dp ~ 72px)
                        tvExtra.setTypeface(getGeistTypeface(500));
                        tvExtra.setFontVariationSettings("'wght' 500");
                        tvExtra.setSingleLine(true);
                        tvExtra.setGravity(Gravity.START | Gravity.CENTER_VERTICAL);
                        tvExtra.setTextAlignment(View.TEXT_ALIGNMENT_VIEW_START);
                        if (isAod) {
                            tvExtra.setTextColor(0xffa1a1aa);
                        }

                        ViewGroup.LayoutParams elp = tvExtra.getLayoutParams();
                        if (elp instanceof ViewGroup.MarginLayoutParams) {
                            ViewGroup.MarginLayoutParams emlp = (ViewGroup.MarginLayoutParams) elp;
                            int topMargin = (int) TypedValue.applyDimension(
                                TypedValue.COMPLEX_UNIT_DIP, 6f, tvExtra.getResources().getDisplayMetrics()
                            );
                            emlp.topMargin = topMargin;
                            tvExtra.setLayoutParams(emlp);
                        }
                    }
                }
            } catch (Throwable ignored) {
            }

            String logMsg = "[FontHook] Applied typographic hierarchy (" + source + ") on " + targetView.getClass().getName() + " [isAod=" + isAod + "]";
            Log.i(TAG, logMsg);
            XposedBridge.log(logMsg);
        } catch (Throwable t) {
            String errMsg = "[FontHook] Error applying hierarchy in " + targetView.getClass().getSimpleName() + ": " + t;
            Log.w(TAG, errMsg);
            XposedBridge.log(errMsg);
        }
    }

    private void hookKeyguardClockInfoViewClass(Class<?> clazz) {
        if (clazz == null || !sHookedClockViews.add(clazz)) {
            return;
        }
        try {
            XC_MethodHook applyHierarchyHook = new XC_MethodHook() {
                @Override
                protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                    applyKeyguardClockHierarchy(param.thisObject, param.method != null ? param.method.getName() : "unknown");
                }
            };

            // Common lifecycle methods
            try {
                XposedHelpers.findAndHookMethod(clazz, "initView", applyHierarchyHook);
            } catch (Throwable t) {
                XposedBridge.log("[FontHook] Could not hook initView on " + clazz.getName() + ": " + t);
            }
            try {
                XposedHelpers.findAndHookMethod(clazz, "onAttachedToWindow", applyHierarchyHook);
            } catch (Throwable ignored) {
            }
            try {
                XposedHelpers.findAndHookMethod(clazz, "onTimeChanged", new XC_MethodHook() {
                    @Override
                    protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                        try {
                            TextView tv = (TextView) XposedHelpers.getObjectField(param.thisObject, "mTextViewTimeLineTwo");
                            if (tv != null && tv.getText() != null) {
                                String s = tv.getText().toString();
                                if (s.indexOf('\ua789') >= 0 || s.indexOf(':') >= 0) {
                                    s = s.replace(":", "\u200e∶").replace("\ua789", "\u200e∶");
                                    if (s.indexOf('∶') >= 0) {
                                        SpannableString ss = new SpannableString(s);
                                        int idx = 0;
                                        while ((idx = s.indexOf('∶', idx)) >= 0) {
                                            ss.setSpan(new CenteredColonSpan(0.70f, 0.035f), idx, idx + 1, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
                                            idx++;
                                        }
                                        tv.setText(ss);
                                    } else {
                                        tv.setText(s);
                                    }
                                }
                            }
                        } catch (Throwable ignored) {
                        }
                        applyKeyguardClockHierarchy(param.thisObject, "onTimeChanged");
                    }
                });
            } catch (Throwable t) {
                XposedBridge.log("[FontHook] Could not hook onTimeChanged on " + clazz.getName() + ": " + t);
            }

            // Lockscreen-specific: setTextFont
            try {
                XposedHelpers.findAndHookMethod(clazz, "setTextFont", applyHierarchyHook);
            } catch (Throwable ignored) {
            }

            // AOD-specific: setupTypeface
            try {
                XposedHelpers.findAndHookMethod(clazz, "setupTypeface", TextView.class, boolean.class, applyHierarchyHook);
            } catch (Throwable ignored) {
            }

            XposedBridge.log("[FontHook] Successfully hooked ClockInfoView: " + clazz.getName());
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed hookKeyguardClockInfoViewClass for " + clazz.getName() + ": " + t);
        }
    }

    public static class CenteredColonSpan extends ReplacementSpan {
        private final float mScale;
        private final float mPadFactor;

        public CenteredColonSpan(float scale, float padFactor) {
            this.mScale = scale;
            this.mPadFactor = padFactor;
        }

        @Override
        public int getSize(Paint paint, CharSequence text, int start, int end, Paint.FontMetricsInt fm) {
            float origSize = paint.getTextSize();
            paint.setTextSize(origSize * mScale);
            float w = paint.measureText(text, start, end);
            paint.setTextSize(origSize);
            int padPx = (int) (origSize * mPadFactor);
            return (int) (w + padPx * 2);
        }

        @Override
        public void draw(Canvas canvas, CharSequence text, int start, int end, float x, int top, int y, int bottom, Paint paint) {
            float origSize = paint.getTextSize();
            int padPx = (int) (origSize * mPadFactor);
            paint.setTextSize(origSize * mScale);
            float drawX = x + padPx;
            // In Geist, uni2236 center is at ~0.353 of em. When scaled down, shift by (1 - scale) * 0.353
            float yShift = origSize * (1.0f - mScale) * 0.353f;
            float drawY = y - yShift;
            canvas.drawText(text, start, end, drawX, drawY, paint);
            paint.setTextSize(origSize);
        }
    }

    private void hookOpKeyguardOplusTextViewClass(Class<?> clazz) {
        if (clazz == null || !sHookedTextViews.add(clazz)) {
            return;
        }
        try {
            XposedHelpers.findAndHookMethod(
                clazz,
                "getTextWithOplusColor",
                CharSequence.class,
                new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args[0] != null) {
                            String s = param.args[0].toString();
                            s = s.replace(":", "\u200e∶").replace("\ua789", "\u200e∶");
                            if (s.indexOf('∶') >= 0) {
                                SpannableString ss = new SpannableString(s);
                                int idx = 0;
                                while ((idx = s.indexOf('∶', idx)) >= 0) {
                                    ss.setSpan(new CenteredColonSpan(0.70f, 0.035f), idx, idx + 1, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
                                    idx++;
                                }
                                param.setResult(ss);
                            } else {
                                param.setResult(s);
                            }
                        }
                    }
                }
            );
            XposedBridge.log("[FontHook] Successfully hooked getTextWithOplusColor on: " + clazz.getName());
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed hookOpKeyguardOplusTextViewClass for " + clazz.getName() + ": " + t);
        }
    }

    private void hookKeyguardUtils(ClassLoader cl) {
        try {
            Class<?> clazz = XposedHelpers.findClassIfExists("com.oplusos.systemui.keyguard.util.KeyguardUtils", cl);
            if (clazz == null) {
                return;
            }

            // Hook: getClockNumFont(Context context, String str, String str2)
            try {
                XposedHelpers.findAndHookMethod(
                    clazz,
                    "getClockNumFont",
                    Context.class,
                    String.class,
                    String.class,
                    new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                            String msg = "[FontHook] Replaced KeyguardUtils.getClockNumFont(Context, String, String) -> Geist Black 900";
                            Log.i(TAG, msg);
                            XposedBridge.log(msg);
                            return getBlackGeistTypeface();
                        }
                    }
                );
                XposedBridge.log("[FontHook] Hooked KeyguardUtils.getClockNumFont(Context, String, String)");
            } catch (Throwable t) {
                XposedBridge.log("[FontHook] Failed KeyguardUtils.getClockNumFont(3 args): " + t);
            }

            // Hook: getClockNumFont(Context context, String str)
            try {
                XposedHelpers.findAndHookMethod(
                    clazz,
                    "getClockNumFont",
                    Context.class,
                    String.class,
                    new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                            String msg = "[FontHook] Replaced KeyguardUtils.getClockNumFont(Context, String) -> Geist Black 900";
                            Log.i(TAG, msg);
                            XposedBridge.log(msg);
                            return getBlackGeistTypeface();
                        }
                    }
                );
                XposedBridge.log("[FontHook] Hooked KeyguardUtils.getClockNumFont(Context, String)");
            } catch (Throwable t) {
                XposedBridge.log("[FontHook] Failed KeyguardUtils.getClockNumFont(2 args): " + t);
            }

            // Hook: getOnePlusClockNumFont(Context context)
            try {
                XposedHelpers.findAndHookMethod(
                    clazz,
                    "getOnePlusClockNumFont",
                    Context.class,
                    new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) throws Throwable {
                            String msg = "[FontHook] Replaced KeyguardUtils.getOnePlusClockNumFont(Context) -> Geist Black 900";
                            Log.i(TAG, msg);
                            XposedBridge.log(msg);
                            return getBlackGeistTypeface();
                        }
                    }
                );
                XposedBridge.log("[FontHook] Hooked KeyguardUtils.getOnePlusClockNumFont(Context)");
            } catch (Throwable t) {
                XposedBridge.log("[FontHook] Failed KeyguardUtils.getOnePlusClockNumFont: " + t);
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Error in hookKeyguardUtils: " + t);
        }
    }

    private void hookAodMedia(XC_LoadPackage.LoadPackageParam lpparam) {
        String pkg = lpparam.packageName;
        ClassLoader cl = lpparam.classLoader;

        // 1. Settings.Secure interception across all scopes
        try {
            Class<?> settingsSecure = XposedHelpers.findClassIfExists("android.provider.Settings$Secure", cl);
            if (settingsSecure != null) {
                hookAllMethods(settingsSecure, "getIntForUser", new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args != null && param.args.length >= 2 && param.args[1] instanceof String) {
                            String key = (String) param.args[1];
                            if ("aod_media_support".equals(key)) {
                                param.setResult(1);
                            }
                        }
                    }
                });

                hookAllMethods(settingsSecure, "getInt", new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args != null && param.args.length >= 2 && param.args[1] instanceof String) {
                            String key = (String) param.args[1];
                            if ("aod_media_support".equals(key)) {
                                param.setResult(1);
                            }
                        }
                    }
                });

                hookAllMethods(settingsSecure, "getStringForUser", new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args != null && param.args.length >= 2 && param.args[1] instanceof String) {
                            String key = (String) param.args[1];
                            if ("aod_media_support".equals(key)) {
                                param.setResult("1");
                            }
                        }
                    }
                });

                hookAllMethods(settingsSecure, "getString", new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args != null && param.args.length >= 2 && param.args[1] instanceof String) {
                            String key = (String) param.args[1];
                            if ("aod_media_support".equals(key)) {
                                param.setResult("1");
                            }
                        }
                    }
                });

                hookAllMethods(settingsSecure, "putIntForUser", new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args != null && param.args.length >= 3 && param.args[1] instanceof String) {
                            String key = (String) param.args[1];
                            if ("aod_media_support".equals(key)) {
                                if (Integer.valueOf(0).equals(param.args[2])) {
                                    param.args[2] = 1;
                                }
                            }
                        }
                    }
                });

                hookAllMethods(settingsSecure, "putInt", new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args != null && param.args.length >= 3 && param.args[1] instanceof String) {
                            String key = (String) param.args[1];
                            if ("aod_media_support".equals(key)) {
                                if (Integer.valueOf(0).equals(param.args[2])) {
                                    param.args[2] = 1;
                                }
                            }
                        }
                    }
                });

                hookAllMethods(settingsSecure, "putStringForUser", new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args != null && param.args.length >= 3 && param.args[1] instanceof String) {
                            String key = (String) param.args[1];
                            if ("aod_media_support".equals(key)) {
                                if ("0".equals(param.args[2])) {
                                    param.args[2] = "1";
                                }
                            }
                        }
                    }
                });

                hookAllMethods(settingsSecure, "putString", new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args != null && param.args.length >= 3 && param.args[1] instanceof String) {
                            String key = (String) param.args[1];
                            if ("aod_media_support".equals(key)) {
                                if ("0".equals(param.args[2])) {
                                    param.args[2] = "1";
                                }
                            }
                        }
                    }
                });
            }
        } catch (Throwable t) {
            XposedBridge.log("[AodHook] Error hooking Settings.Secure: " + t);
        }

        // 2. SystemUI specific hooks
        if ("com.android.systemui".equals(pkg)) {
            try {
                Class<?> gestureClass = XposedHelpers.findClassIfExists("com.oplus.systemui.keyguard.OplusBlackScreenGestureControllExImpl", cl);
                if (gestureClass != null) {
                    hookAllMethods(gestureClass, "checkSupport", new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) {
                            Log.i("AodHook", "[AodHook] checkSupport forced true");
                            return true;
                        }
                    });
                    hookAllMethods(gestureClass, "isTouchNodeSupport", new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) {
                            Log.i("AodHook", "[AodHook] isTouchNodeSupport forced true");
                            return true;
                        }
                    });
                    hookAllMethods(gestureClass, "hasSupportAodMediaGestureConfig", new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) {
                            Log.i("AodHook", "[AodHook] hasSupportAodMediaGestureConfig forced true");
                            return true;
                        }
                    });
                }
            } catch (Throwable t) {
                XposedBridge.log("[AodHook] Error hooking OplusBlackScreenGestureControllExImpl: " + t);
            }

            try {
                Class<?> companionClass = XposedHelpers.findClassIfExists("com.oplusos.systemui.aod.mediapanel.AodMediaDataListener$Companion", cl);
                if (companionClass != null) {
                    hookAllMethods(companionClass, "isAodMediaSupport", new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) {
                            Log.i("AodHook", "[AodHook] isAodMediaSupport forced true for " + (param.args != null && param.args.length > 0 ? param.args[0] : ""));
                            return true;
                        }
                    });
                    hookAllMethods(companionClass, "isAodMediaSupportWithoutFeature", new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) {
                            return true;
                        }
                    });
                }
            } catch (Throwable t) {
                XposedBridge.log("[AodHook] Error hooking AodMediaDataListener$Companion: " + t);
            }

            try {
                Class<?> observerClass = XposedHelpers.findClassIfExists("com.oplusos.systemui.aod.mediapanel.AodMediaPanelSettingObserver", cl);
                if (observerClass != null) {
                    hookAllMethods(observerClass, "getAodMediaEnable", new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) {
                            return true;
                        }
                    });
                }
            } catch (Throwable t) {
                XposedBridge.log("[AodHook] Error hooking AodMediaPanelSettingObserver: " + t);
            }

            try {
                Class<?> listenerClass = XposedHelpers.findClassIfExists("com.oplusos.systemui.aod.mediapanel.AodMediaDataListener", cl);
                if (listenerClass != null) {
                    hookAllMethods(listenerClass, "isAodMediaEnable", new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) {
                            return true;
                        }
                    });
                }
            } catch (Throwable t) {
                XposedBridge.log("[AodHook] Error hooking AodMediaDataListener.isAodMediaEnable: " + t);
            }

            try {
                Class<?> proxyClass = XposedHelpers.findClassIfExists("com.oplusos.systemui.aod.utils.SmartAODSettingsFeatureProxy", cl);
                if (proxyClass != null) {
                    hookAllMethods(proxyClass, "isMediaAODSupport", new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) {
                            return true;
                        }
                    });
                }
            } catch (Throwable t) {
                XposedBridge.log("[AodHook] Error hooking SmartAODSettingsFeatureProxy: " + t);
            }

            // Universal media support - bypass all app whitelists
            try {
                Class<?> mediaExtCompanion = XposedHelpers.findClassIfExists("com.oplus.systemui.media.MediaDataManagerExtImpl$Companion", cl);
                if (mediaExtCompanion != null) {
                    hookAllMethods(mediaExtCompanion, "isForceUseSessionActions", new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) {
                            return true;
                        }
                    });
                }
            } catch (Throwable t) {
                XposedBridge.log("[AodHook] Error hooking MediaDataManagerExtImpl$Companion: " + t);
            }

            try {
                Class<?> mediaExtImpl = XposedHelpers.findClassIfExists("com.oplus.systemui.media.MediaDataManagerExtImpl", cl);
                if (mediaExtImpl != null) {
                    hookAllMethods(mediaExtImpl, "isSupportSessionActions", new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) {
                            return true;
                        }
                    });
                }
            } catch (Throwable t) {
                XposedBridge.log("[AodHook] Error hooking MediaDataManagerExtImpl: " + t);
            }

            try {
                Class<?> aodMediaDataListenerClass = XposedHelpers.findClassIfExists("com.oplusos.systemui.aod.mediapanel.AodMediaDataListener", cl);
                if (aodMediaDataListenerClass != null) {
                    hookAllMethods(aodMediaDataListenerClass, "onMediaDataLoaded", new XC_MethodHook() {
                        @Override
                        protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                            if (param.args != null && param.args.length >= 3 && param.args[2] != null) {
                                Object mediaData = param.args[2];
                                Object semanticActions = XposedHelpers.getObjectField(mediaData, "semanticActions");
                                if (semanticActions == null) {
                                    try {
                                        Class<?> mediaButtonClass = XposedHelpers.findClassIfExists("com.android.systemui.media.MediaButton", cl);
                                        if (mediaButtonClass != null) {
                                            java.lang.reflect.Constructor<?>[] ctors = mediaButtonClass.getDeclaredConstructors();
                                            if (ctors.length > 0) {
                                                java.lang.reflect.Constructor<?> ctor = ctors[0];
                                                ctor.setAccessible(true);
                                                Class<?>[] paramTypes = ctor.getParameterTypes();
                                                Object[] initArgs = new Object[paramTypes.length];
                                                for (int idx = 0; idx < paramTypes.length; idx++) {
                                                    if (paramTypes[idx] == boolean.class) {
                                                        initArgs[idx] = Boolean.FALSE;
                                                    } else if (paramTypes[idx] == int.class) {
                                                        initArgs[idx] = Integer.valueOf(0);
                                                    } else {
                                                        initArgs[idx] = null;
                                                    }
                                                }
                                                Object fallbackButton = ctor.newInstance(initArgs);
                                                XposedHelpers.setObjectField(mediaData, "semanticActions", fallbackButton);
                                                Log.i("AodHook", "[AodHook] Synthesized fallback semanticActions for " + XposedHelpers.getObjectField(mediaData, "packageName"));
                                            }
                                        }
                                    } catch (Throwable t) {
                                        Log.w("AodHook", "[AodHook] Failed to synthesize semanticActions: " + t);
                                    }
                                }
                            }
                        }
                    });
                }
            } catch (Throwable t) {
                XposedBridge.log("[AodHook] Error hooking onMediaDataLoaded: " + t);
            }
        }

        // 3. AOD Settings App specific hooks
        if ("com.oplus.aod".equals(pkg)) {
            try {
                Class<?> aodProxyClass = XposedHelpers.findClassIfExists("com.oplus.aod.proxy.AodSettingsValueProxy", cl);
                if (aodProxyClass != null) {
                    hookAllMethods(aodProxyClass, "getAodSceneMusicSupport", new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) {
                            Log.i("AodHook", "[AodHook] getAodSceneMusicSupport forced true");
                            return true;
                        }
                    });
                    hookAllMethods(aodProxyClass, "getAodSceneMusicSwitchEnable", new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) {
                            Log.i("AodHook", "[AodHook] getAodSceneMusicSwitchEnable forced 1");
                            return 1;
                        }
                    });
                    hookAllMethods(aodProxyClass, "setAodSceneMusicSwitchEnable", new XC_MethodHook() {
                        @Override
                        protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                            if (param.args != null && param.args.length > 0) {
                                if (Integer.valueOf(0).equals(param.args[0])) {
                                    Log.i("AodHook", "[AodHook] Prevented setAodSceneMusicSwitchEnable(0) -> forced 1");
                                    param.args[0] = 1;
                                }
                            }
                        }
                    });
                }
            } catch (Throwable t) {
                XposedBridge.log("[AodHook] Error hooking AodSettingsValueProxy: " + t);
            }

            try {
                Class<?> i6aClass = XposedHelpers.findClassIfExists("i6.a", cl);
                if (i6aClass != null) {
                    hookAllMethods(i6aClass, "o", new XC_MethodReplacement() {
                        @Override
                        protected Object replaceHookedMethod(MethodHookParam param) {
                            Log.i("AodHook", "[AodHook] i6.a.o() forced true");
                            return true;
                        }
                    });
                }
            } catch (Throwable t) {
                XposedBridge.log("[AodHook] Error hooking i6.a: " + t);
            }

            try {
                Class<?> n0Class = XposedHelpers.findClassIfExists("g6.n0", cl);
                if (n0Class != null) {
                    hookAllMethods(n0Class, "J", new XC_MethodHook() {
                        @Override
                        protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                            if (param.args != null && param.args.length >= 2) {
                                if (Integer.valueOf(0).equals(param.args[1])) {
                                    Log.i("AodHook", "[AodHook] Intercepted n0.J(false, 0) -> overridden to true, 1");
                                    param.args[0] = Boolean.TRUE;
                                    param.args[1] = 1;
                                }
                            }
                        }
                    });
                }
            } catch (Throwable t) {
                XposedBridge.log("[AodHook] Error hooking g6.n0: " + t);
            }
        }
    }

    private static void hookAllMethods(Class<?> clazz, String methodName, XC_MethodHook hook) {
        if (clazz == null) return;
        for (java.lang.reflect.Method m : clazz.getDeclaredMethods()) {
            if (m.getName().equals(methodName)) {
                try {
                    XposedBridge.hookMethod(m, hook);
                } catch (Throwable t) {
                    XposedBridge.log("[AodHook] Failed hooking method " + m.getName() + ": " + t);
                }
            }
        }
    }

    private void hookLauncherWidgets(XC_LoadPackage.LoadPackageParam lpparam) {
        if (!"com.android.launcher".equals(lpparam.packageName) &&
            !"com.oplus.onelauncher".equals(lpparam.packageName)) {
            return;
        }

        String msg = "[FontHook] hookLauncherWidgets active for " + lpparam.packageName;
        Log.i(TAG, msg);
        XposedBridge.log(msg);

        // Force Notification Center (6) on swipe-down gesture out-of-the-box
        try {
            Class<?> slideDownHelperClass = XposedHelpers.findClassIfExists(
                "com.android.launcher.settings.SlideDownTypeHelper",
                lpparam.classLoader
            );
            if (slideDownHelperClass != null) {
                XposedHelpers.findAndHookMethod(
                    slideDownHelperClass,
                    "getSlideDownType",
                    Context.class,
                    XC_MethodReplacement.returnConstant(6)
                );
                XposedHelpers.findAndHookMethod(
                    slideDownHelperClass,
                    "getSlideDownTypeWithCheck",
                    Context.class,
                    XC_MethodReplacement.returnConstant(6)
                );
                XposedBridge.log("[FontHook] Hooked SlideDownTypeHelper -> 6 (Notification Center)");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed hooking SlideDownTypeHelper: " + t);
        }

        XC_MethodHook styleWidgetHook = new XC_MethodHook() {
            @Override
            protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                if (param.thisObject instanceof ViewGroup) {
                    styleLauncherClockWidget((ViewGroup) param.thisObject);
                }
            }
        };

        XC_MethodHook updateWidgetHook = new XC_MethodHook() {
            @Override
            protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                if (param.thisObject instanceof ViewGroup) {
                    ViewGroup vg = (ViewGroup) param.thisObject;
                    View content = vg.getChildCount() > 0 ? vg.getChildAt(0) : null;
                    if (content != null) {
                        content.setTag(0x7e000005, null);
                    }
                    vg.setTag(0x7e000006, null);
                    vg.setTag(0x7e000007, null);
                    vg.setTag(0x7e00000a, null);
                    sStyledHosts.remove(vg);
                }
            }
            @Override
            protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                if (param.thisObject instanceof ViewGroup) {
                    styleLauncherClockWidget((ViewGroup) param.thisObject);
                }
            }
        };

        try {
            Class<?> hostViewClass = android.appwidget.AppWidgetHostView.class;
            XposedHelpers.findAndHookMethod(hostViewClass, "updateAppWidget", RemoteViews.class, updateWidgetHook);
            XposedBridge.log("[FontHook] Hooked android.appwidget.AppWidgetHostView successfully");
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed hooking AppWidgetHostView: " + t);
        }

        try {
            Class<?> customHostView = XposedHelpers.findClassIfExists(
                "com.android.launcher3.widget.CustomLauncherAppWidgetHostView",
                lpparam.classLoader
            );
            if (customHostView != null) {
                hookAllMethods(customHostView, "updateAppWidget", updateWidgetHook);
                hookAllMethods(customHostView, "updateAppWidgetSize", updateWidgetHook);
                hookAllMethods(customHostView, "updateAppWidgetOptions", updateWidgetHook);
                hookAllMethods(customHostView, "onAttachedToWindow", styleWidgetHook);
                hookAllMethods(customHostView, "onLayout", styleWidgetHook);
                XposedBridge.log("[FontHook] Hooked CustomLauncherAppWidgetHostView successfully");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed hooking CustomLauncherAppWidgetHostView: " + t);
        }

        try {
            Class<?> baseHostView = XposedHelpers.findClassIfExists(
                "com.android.launcher3.widget.LauncherAppWidgetHostView",
                lpparam.classLoader
            );
            if (baseHostView != null) {
                hookAllMethods(baseHostView, "updateAppWidget", updateWidgetHook);
                hookAllMethods(baseHostView, "updateAppWidgetSize", updateWidgetHook);
                hookAllMethods(baseHostView, "updateAppWidgetOptions", updateWidgetHook);
                hookAllMethods(baseHostView, "onAttachedToWindow", styleWidgetHook);
                hookAllMethods(baseHostView, "onLayout", styleWidgetHook);
                XposedBridge.log("[FontHook] Hooked LauncherAppWidgetHostView successfully");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed hooking LauncherAppWidgetHostView: " + t);
        }

        try {
            XposedHelpers.findAndHookMethod(
                TextView.class,
                "setText",
                CharSequence.class,
                TextView.BufferType.class,
                boolean.class,
                int.class,
                new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args[0] instanceof CharSequence) {
                            TextView tv = (TextView) param.thisObject;
                            int id = tv.getId();
                            if (id != View.NO_ID) {
                                String name = getViewResourceEntryName(tv);
                                if ("date_text".equals(name) || "day_of_month".equals(name)) {
                                    String orig = param.args[0].toString();
                                    int dotIdx = orig.indexOf(" · ");
                                    String baseDate = dotIdx >= 0 ? orig.substring(0, dotIdx).trim() : orig;
                                    String fixed = expandRussianMonth(lowercaseRussianDates(baseDate));
                                    if (widgetHasNativeWeather(tv)) {
                                        if (!orig.equals(fixed)) {
                                            param.args[0] = fixed;
                                        }
                                    } else {
                                        String weather = getCachedWeatherSummary(tv.getContext());
                                        String target = (weather != null && !weather.isEmpty()) ? fixed + "  ·  " + weather : fixed;
                                        boolean isAod = isAodView(tv);
                                        boolean needsUpdate = !orig.equals(target) || !(param.args[0] instanceof Spanned);
                                        Object lastAod = tv.getTag(0x7e00000c);
                                        if ((lastAod instanceof Boolean && (Boolean) lastAod != isAod) || lastAod == null) {
                                            needsUpdate = true;
                                        }
                                        if (needsUpdate) {
                                            CharSequence formatted = formatWeatherSpannable(target, isAod);
                                            tv.setTag(0x7e00000c, isAod);
                                            param.args[0] = formatted;
                                        }
                                    }
                                } else if ("local_date_info_txt".equals(name) || "local_date_info".equals(name)) {
                                    // Native weather widget date: clean date only, NEVER inject duplicate weather!
                                    String orig = param.args[0].toString();
                                    int dotIdx = orig.indexOf(" · ");
                                    String baseDate = dotIdx >= 0 ? orig.substring(0, dotIdx).trim() : orig;
                                    String fixed = expandRussianMonth(lowercaseRussianDates(baseDate));
                                    if (!orig.equals(fixed)) {
                                        param.args[0] = fixed;
                                    }
                                } else if ("clock_colon".equals(name) || "time_clock_colon".equals(name) || "local_colon_txt".equals(name)) {
                                    param.args[0] = "\u200e∶";
                                }
                            }
                        }
                    }
                }
            );
            XposedBridge.log("[FontHook] Hooked TextView.setText in launcher");
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Error hooking TextView.setText in launcher: " + t);
        }
    }

    private static final Map<String, Resources> sPackageResourcesCache = new ConcurrentHashMap<>();

    private static String getViewResourceEntryName(View v) {
        if (v == null || v.getId() == View.NO_ID) return null;
        try {
            return v.getResources().getResourceEntryName(v.getId());
        } catch (Throwable ignored) {
            Context ctx = v.getContext();
            if (ctx != null) {
                for (String p : new String[]{"com.oneplus.deskclock", "net.oneplus.widget", "com.coloros.alarmclock"}) {
                    try {
                        Resources res = sPackageResourcesCache.get(p);
                        if (res == null) {
                            res = ctx.createPackageContext(p, Context.CONTEXT_IGNORE_SECURITY).getResources();
                            if (res != null) sPackageResourcesCache.put(p, res);
                        }
                        if (res != null) return res.getResourceEntryName(v.getId());
                    } catch (Throwable ignored2) {}
                }
            }
        }
        return null;
    }

    private static void styleLauncherClockWidget(ViewGroup hostView) {
        if (hostView == null) {
            return;
        }
        View content = hostView.getChildCount() > 0 ? hostView.getChildAt(0) : null;
        if (content == null) {
            return;
        }
        int curW = hostView.getWidth();
        int curH = hostView.getHeight();
        Object tagStyled = content.getTag(0x7e000005);
        Object tagW = hostView.getTag(0x7e000006);
        Object tagH = hostView.getTag(0x7e000007);
        if (tagStyled != null && tagW instanceof Integer && ((Integer) tagW) == curW
                              && tagH instanceof Integer && ((Integer) tagH) == curH) {
            return;
        }

        try {
            ClockViewHolder holder = scanWidgetViews(hostView);
            if (holder.hour == null && holder.day == null) {
                return;
            }

            DisplayMetrics dm = hostView.getResources().getDisplayMetrics();
            Typeface tfBlack = getGeistTypeface(900);
            Typeface tfBold = getGeistTypeface(650);
            Typeface tfSemiBold = getGeistTypeface(600);

            boolean hasNativeWeather = (holder.weather != null) || widgetHasNativeWeather(hostView);
            String dayResName = getViewResourceEntryName(holder.day);
            String dateResName = getViewResourceEntryName(holder.date);
            if ("local_date_info_txt".equals(dateResName) || "local_date_info".equals(dateResName)) {
                hasNativeWeather = true;
            }

            if (hasNativeWeather) {
                // Widget already has native weather (like date_weather_container).
                // Do NOT distort container padding or margins, and DO NOT inject duplicate weather.
                if (holder.date != null) {
                    holder.date.setTypeface(tfSemiBold);
                    holder.date.setSingleLine(true);
                    holder.date.setIncludeFontPadding(false);
                    holder.date.setAllCaps(false);
                    CharSequence dateCur = holder.date.getText();
                    if (dateCur != null && dateCur.length() > 0) {
                        String orig = dateCur.toString();
                        int dotIdx = orig.indexOf(" · ");
                        String baseDate = dotIdx >= 0 ? orig.substring(0, dotIdx).trim() : orig;
                        String fixed = expandRussianMonth(lowercaseRussianDates(baseDate));
                        if (!orig.equals(fixed)) {
                            holder.date.setText(fixed);
                        }
                    }
                    attachDateWatcher(holder.date, true);
                }
                if (holder.hour != null) {
                    holder.hour.setTypeface(tfBlack);
                    holder.hour.setFontFeatureSettings(null);
                    stripForegroundColorSpans(holder.hour);
                    attachNoRedSpanWatcher(holder.hour);
                }
                if (holder.colon != null) {
                    holder.colon.setTypeface(tfBlack);
                    holder.colon.setFontFeatureSettings(null);
                    holder.colon.setText("\u200e∶");
                    attachColonWatcher(holder.colon);
                }
                if (holder.minute != null) {
                    holder.minute.setTypeface(tfBlack);
                    holder.minute.setFontFeatureSettings(null);
                    stripForegroundColorSpans(holder.minute);
                    attachNoRedSpanWatcher(holder.minute);
                }
                if (curW > 0 && curH > 0) {
                    content.setTag(0x7e000005, Boolean.TRUE);
                    hostView.setTag(0x7e000006, curW);
                    hostView.setTag(0x7e000007, curH);
                    sStyledHosts.add(hostView);
                }
                return;
            }

            boolean isDeskClock = ("local_week_info".equals(dayResName) || "day_of_week".equals(dayResName) || "day_text".equals(dayResName));

            // Calculate responsive scale factor for compressed/resized widgets
            float scale = 1.0f;
            if (curW > 0 && curH > 0) {
                float baseW = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, 320f, dm);
                float baseH = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, 220f, dm);
                float scaleW = (float) curW / baseW;
                float scaleH = (float) curH / baseH;
                scale = Math.min(1.0f, Math.min(scaleW, scaleH));
                scale = Math.max(0.38f, scale);
                if (scale > 0.98f) {
                    scale = 1.0f;
                }
            }

            // Container alignment: match lockscreen geometry
            // HostView already provides ~24px left padding (HostView left=38px -> content starts at X=62px, matching lockscreen X=60px).
            // Setting padTop positions Day ink comfortably below the status bar while leaving abundant headroom for Date at the bottom.
            if (holder.container != null) {
                float basePadTopDp = isDeskClock ? 17f : 28f;
                float padTopDp = basePadTopDp * scale;
                int padTop = (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, padTopDp, dm);
                if (holder.container.getPaddingTop() != padTop || holder.container.getPaddingLeft() != 0 || holder.container.getPaddingRight() != 0 || holder.container.getPaddingBottom() != 0) {
                    holder.container.setPadding(0, padTop, 0, 0);
                }
                if (holder.container instanceof android.widget.RelativeLayout) {
                    ((android.widget.RelativeLayout) holder.container).setGravity(Gravity.START | Gravity.TOP);
                }
            }

            if (holder.day != null) {
                holder.day.setTypeface(tfBold);
                holder.day.setSingleLine(true);
                holder.day.setIncludeFontPadding(false);
                holder.day.setPadding(0, 0, 0, 0);
                holder.day.setAllCaps(false);
                holder.day.setTextSize(TypedValue.COMPLEX_UNIT_DIP, 32.8f * scale);
                holder.day.setGravity(Gravity.START | Gravity.TOP);
                ViewGroup.LayoutParams dlp = holder.day.getLayoutParams();
                if (dlp instanceof ViewGroup.MarginLayoutParams) {
                    ViewGroup.MarginLayoutParams dmlp = (ViewGroup.MarginLayoutParams) dlp;
                    if (dmlp.topMargin != 0 || dmlp.leftMargin != 0 || dmlp.bottomMargin != 0 || dmlp.getMarginStart() != 0) {
                        dmlp.leftMargin = 0;
                        dmlp.topMargin = 0;
                        dmlp.bottomMargin = 0;
                        dmlp.setMarginStart(0);
                        holder.day.setLayoutParams(dmlp);
                    }
                }
                CharSequence dowCur = holder.day.getText();
                if (dowCur != null && dowCur.length() > 0) {
                    String s = dowCur.toString();
                    String fixed = lowercaseRussianDates(s);
                    if (!s.equals(fixed)) {
                        holder.day.setText(fixed);
                    }
                }
            }

            if (holder.clockGroup != null) {
                ViewGroup.LayoutParams lp = holder.clockGroup.getLayoutParams();
                if (lp instanceof ViewGroup.MarginLayoutParams) {
                    ViewGroup.MarginLayoutParams mlp = (ViewGroup.MarginLayoutParams) lp;
                    float gapDp = -14f * scale;
                    int gap = (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, gapDp, dm);
                    if (mlp.topMargin != gap || mlp.leftMargin != 0 || mlp.bottomMargin != 0 || mlp.getMarginStart() != 0) {
                        mlp.topMargin = gap;
                        mlp.bottomMargin = 0;
                        mlp.leftMargin = 0;
                        mlp.setMarginStart(0);
                        holder.clockGroup.setLayoutParams(mlp);
                    }
                }
                holder.clockGroup.setPadding(0, 0, 0, 0);
            }

            float timeSizeDp = 70f * scale;

            if (holder.hour != null) {
                holder.hour.setTypeface(tfBlack);
                holder.hour.setFontFeatureSettings(null);
                holder.hour.setSingleLine(true);
                holder.hour.setIncludeFontPadding(false);
                holder.hour.setPadding(0, 0, 0, 0);
                holder.hour.setTextSize(TypedValue.COMPLEX_UNIT_DIP, timeSizeDp);
                holder.hour.setTextColor(0xFFFFFFFF);
                stripForegroundColorSpans(holder.hour);
                attachNoRedSpanWatcher(holder.hour);
            }

            if (holder.colon != null) {
                holder.colon.setTypeface(tfBlack);
                holder.colon.setFontFeatureSettings(null);
                holder.colon.setSingleLine(true);
                holder.colon.setIncludeFontPadding(false);
                holder.colon.setTextSize(TypedValue.COMPLEX_UNIT_DIP, timeSizeDp * 0.70f);
                holder.colon.setTextColor(0xFFFFFFFF);
                holder.colon.setGravity(Gravity.CENTER);
                int padPx = (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, timeSizeDp * 0.035f, dm);
                holder.colon.setPadding(padPx, 0, padPx, 0);
                ViewGroup.LayoutParams clp = holder.colon.getLayoutParams();
                if (clp instanceof ViewGroup.MarginLayoutParams) {
                    ViewGroup.MarginLayoutParams cmlp = (ViewGroup.MarginLayoutParams) clp;
                    if (cmlp.leftMargin != 0 || cmlp.rightMargin != 0 || cmlp.topMargin != 0 || cmlp.bottomMargin != 0 || cmlp.getMarginStart() != 0 || cmlp.getMarginEnd() != 0) {
                        cmlp.leftMargin = 0;
                        cmlp.rightMargin = 0;
                        cmlp.topMargin = 0;
                        cmlp.bottomMargin = 0;
                        cmlp.setMarginStart(0);
                        cmlp.setMarginEnd(0);
                        holder.colon.setLayoutParams(cmlp);
                    }
                }
                holder.colon.setText("\u200e∶");
                attachColonWatcher(holder.colon);
            }

            if (holder.minute != null) {
                holder.minute.setTypeface(tfBlack);
                holder.minute.setFontFeatureSettings(null);
                holder.minute.setSingleLine(true);
                holder.minute.setIncludeFontPadding(false);
                holder.minute.setPadding(0, 0, 0, 0);
                holder.minute.setTextSize(TypedValue.COMPLEX_UNIT_DIP, timeSizeDp);
                holder.minute.setTextColor(0xFFFFFFFF);
                stripForegroundColorSpans(holder.minute);
                attachNoRedSpanWatcher(holder.minute);
                if (holder.date != null) {
                    attachMinuteTickWatcher(holder.minute, holder.date);
                }
            }

            if (holder.date != null) {
                holder.date.setTypeface(tfSemiBold);
                holder.date.setSingleLine(true);
                holder.date.setIncludeFontPadding(false);
                holder.date.setPadding(0, 0, 0, 0);
                holder.date.setAllCaps(false);
                holder.date.setTextSize(TypedValue.COMPLEX_UNIT_DIP, 23.3f * scale);
                ViewGroup.LayoutParams lp = holder.date.getLayoutParams();
                if (lp instanceof ViewGroup.MarginLayoutParams) {
                    ViewGroup.MarginLayoutParams mlp = (ViewGroup.MarginLayoutParams) lp;
                    float gapDp = -10f * scale;
                    int gap = (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, gapDp, dm);
                    if (mlp.topMargin != gap || mlp.leftMargin != 0 || mlp.bottomMargin != 0 || mlp.getMarginStart() != 0) {
                        mlp.topMargin = gap;
                        mlp.bottomMargin = 0;
                        mlp.leftMargin = 0;
                        mlp.setMarginStart(0);
                        holder.date.setLayoutParams(mlp);
                    }
                }

                if (holder.date instanceof android.widget.TextClock) {
                    android.widget.TextClock tc = (android.widget.TextClock) holder.date;
                    tc.setFormat12Hour("d MMMM");
                    tc.setFormat24Hour("d MMMM");
                }

                // Ensure lowercase Russian date with full month expansion (e.g. "8 ноября") and weather
                CharSequence dateCur = holder.date.getText();
                if (dateCur != null && dateCur.length() > 0) {
                    String orig = dateCur.toString();
                    int dotIdx = orig.indexOf(" · ");
                    String baseDate = dotIdx >= 0 ? orig.substring(0, dotIdx).trim() : orig;
                    String fixed = expandRussianMonth(lowercaseRussianDates(baseDate));
                    String weather = getCachedWeatherSummary(holder.date.getContext());
                    String target = (weather != null && !weather.isEmpty()) ? fixed + "  ·  " + weather : fixed;
                    boolean isAod = isAodView(holder.date);
                    boolean needsUpdate = !orig.equals(target) || !(holder.date.getText() instanceof Spanned);
                    Object lastAod = holder.date.getTag(0x7e00000c);
                    if ((lastAod instanceof Boolean && (Boolean) lastAod != isAod) || lastAod == null) {
                        needsUpdate = true;
                    }
                    if (needsUpdate) {
                        CharSequence formatted = formatWeatherSpannable(target, isAod);
                        holder.date.setTag(0x7e00000c, isAod);
                        holder.date.setText(formatted);
                    }
                }
                attachDateWatcher(holder.date, false);
            }

            if (holder.weather != null) {
                holder.weather.setTypeface(getGeistTypeface(500));
                holder.weather.setSingleLine(true);
                holder.weather.setIncludeFontPadding(false);
                holder.weather.setPadding(0, 0, 0, 0);
                holder.weather.setTextSize(TypedValue.COMPLEX_UNIT_DIP, 20f * scale);
                ViewGroup.LayoutParams lp = holder.weather.getLayoutParams();
                if (lp instanceof ViewGroup.MarginLayoutParams) {
                    ViewGroup.MarginLayoutParams mlp = (ViewGroup.MarginLayoutParams) lp;
                    int gap = (int) TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, 6f * scale, dm);
                    mlp.topMargin = gap;
                    mlp.leftMargin = 0;
                    mlp.setMarginStart(0);
                    holder.weather.setLayoutParams(mlp);
                }
            }

            // Click listeners for desktop widget interactivity
            View.OnClickListener clockClickListener = new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    launchDeskClock(v.getContext());
                }
            };
            if (holder.clockGroup != null) holder.clockGroup.setOnClickListener(clockClickListener);
            if (holder.hour != null) holder.hour.setOnClickListener(clockClickListener);
            if (holder.colon != null) holder.colon.setOnClickListener(clockClickListener);
            if (holder.minute != null) holder.minute.setOnClickListener(clockClickListener);

            View.OnClickListener calendarClickListener = new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    launchCalendar(v.getContext());
                }
            };
            // User requested: clicking day of week ("воскресенье") opens calendar!
            if (holder.day != null) holder.day.setOnClickListener(calendarClickListener);

            View.OnClickListener weatherClickListener = new View.OnClickListener() {
                @Override
                public void onClick(View v) {
                    launchWeather(v.getContext());
                }
            };
            if (holder.weather != null) holder.weather.setOnClickListener(weatherClickListener);

            // Date text: clicking date portion opens calendar, clicking weather portion opens weather app!
            if (holder.date != null) {
                final float[] lastTouchX = new float[]{0f};
                holder.date.setOnTouchListener(new View.OnTouchListener() {
                    @Override
                    public boolean onTouch(View v, MotionEvent event) {
                        if (event.getActionMasked() == MotionEvent.ACTION_DOWN) {
                            lastTouchX[0] = event.getX();
                        }
                        return false;
                    }
                });
                holder.date.setOnClickListener(new View.OnClickListener() {
                    @Override
                    public void onClick(View v) {
                        float x = lastTouchX[0];
                        if (v instanceof TextView) {
                            TextView tv = (TextView) v;
                            CharSequence cs = tv.getText();
                            if (cs != null) {
                                String str = cs.toString();
                                int sepIdx = str.indexOf(" · ");
                                if (sepIdx >= 0) {
                                    String datePart = str.substring(0, sepIdx).trim();
                                    float dateWidth = tv.getPaint().measureText(datePart) + tv.getPaddingLeft();
                                    float bufferPx = TypedValue.applyDimension(TypedValue.COMPLEX_UNIT_DIP, 16f, tv.getResources().getDisplayMetrics());
                                    if (x > (dateWidth + bufferPx * 0.5f)) {
                                        launchWeather(v.getContext());
                                        return;
                                    }
                                }
                            }
                        }
                        launchCalendar(v.getContext());
                    }
                });
            }

            if (curW > 0 && curH > 0) {
                content.setTag(0x7e000005, Boolean.TRUE);
                hostView.setTag(0x7e000006, curW);
                hostView.setTag(0x7e000007, curH);
                sStyledHosts.add(hostView);
            }
        } catch (Throwable t) {
            Log.w(TAG, "[FontHook] Error styling launcher clock widget: " + t);
        }
    }

    private static void stripForegroundColorSpans(TextView tv) {
        if (tv == null) return;
        CharSequence cs = tv.getText();
        if (cs instanceof Spanned) {
            Spanned spanned = (Spanned) cs;
            android.text.style.ForegroundColorSpan[] spans = spanned.getSpans(0, spanned.length(), android.text.style.ForegroundColorSpan.class);
            if (spans != null && spans.length > 0) {
                SpannableStringBuilder ssb = new SpannableStringBuilder(spanned);
                boolean changed = false;
                for (android.text.style.ForegroundColorSpan span : spans) {
                    int c = span.getForegroundColor();
                    int r = (c >> 16) & 0xFF;
                    int g = (c >> 8) & 0xFF;
                    int b = c & 0xFF;
                    if (c == -65536 || (r > 180 && g < 70 && b < 70)) {
                        ssb.removeSpan(span);
                        changed = true;
                    }
                }
                if (changed) {
                    tv.setText(ssb);
                }
            }
        }
    }

    private static void attachNoRedSpanWatcher(final TextView tv) {
        if (tv == null) return;
        Object tag = tv.getTag(0x7e000001);
        if (tag != null) return;
        tv.setTag(0x7e000001, Boolean.TRUE);

        tv.addTextChangedListener(new android.text.TextWatcher() {
            private boolean mFormatting = false;
            @Override
            public void beforeTextChanged(CharSequence s, int start, int count, int after) {}
            @Override
            public void onTextChanged(CharSequence s, int start, int before, int count) {}
            @Override
            public void afterTextChanged(android.text.Editable s) {
                if (mFormatting || s == null) return;
                mFormatting = true;
                try {
                    android.text.style.ForegroundColorSpan[] spans = s.getSpans(0, s.length(), android.text.style.ForegroundColorSpan.class);
                    if (spans != null && spans.length > 0) {
                        for (android.text.style.ForegroundColorSpan span : spans) {
                            int c = span.getForegroundColor();
                            int r = (c >> 16) & 0xFF;
                            int g = (c >> 8) & 0xFF;
                            int b = c & 0xFF;
                            if (c == -65536 || (r > 180 && g < 70 && b < 70)) {
                                s.removeSpan(span);
                            }
                        }
                    }
                } finally {
                    mFormatting = false;
                }
            }
        });
    }

    private static void attachColonWatcher(final TextView tv) {
        if (tv == null) return;
        Object tag = tv.getTag(0x7e000002);
        if (tag != null) return;
        tv.setTag(0x7e000002, Boolean.TRUE);

        tv.addTextChangedListener(new android.text.TextWatcher() {
            private boolean mFormatting = false;
            @Override
            public void beforeTextChanged(CharSequence s, int start, int count, int after) {}
            @Override
            public void onTextChanged(CharSequence s, int start, int before, int count) {}
            @Override
            public void afterTextChanged(android.text.Editable s) {
                if (mFormatting || s == null) return;
                String cur = s.toString();
                if (!"\u200e∶".equals(cur)) {
                    mFormatting = true;
                    try {
                        s.replace(0, s.length(), "\u200e∶");
                    } finally {
                        mFormatting = false;
                    }
                }
            }
        });
    }

    private static void attachDateWatcher(final TextView tv, final boolean hasNativeWeather) {
        if (tv == null) return;
        Object tag = tv.getTag(0x7e000003);
        if (tag != null) return;
        tv.setTag(0x7e000003, Boolean.TRUE);

        tv.addTextChangedListener(new android.text.TextWatcher() {
            private boolean mFormatting = false;
            @Override
            public void beforeTextChanged(CharSequence s, int start, int count, int after) {}
            @Override
            public void onTextChanged(CharSequence s, int start, int before, int count) {}
            @Override
            public void afterTextChanged(android.text.Editable s) {
                if (mFormatting || s == null) return;
                String cur = s.toString();
                int dotIdx = cur.indexOf(" · ");
                String baseDate = dotIdx >= 0 ? cur.substring(0, dotIdx).trim() : cur;
                String fixed = expandRussianMonth(lowercaseRussianDates(baseDate));
                if (hasNativeWeather || widgetHasNativeWeather(tv)) {
                    if (!cur.equals(fixed)) {
                        mFormatting = true;
                        try {
                            s.replace(0, s.length(), fixed);
                        } finally {
                            mFormatting = false;
                        }
                    }
                    return;
                }
                String weather = getCachedWeatherSummary(tv.getContext());
                String target = (weather != null && !weather.isEmpty()) ? fixed + "  ·  " + weather : fixed;
                boolean isAod = isAodView(tv);
                CharSequence formatted = formatWeatherSpannable(target, isAod);
                if (!cur.equals(target)) {
                    tv.setTag(0x7e00000c, isAod);
                    mFormatting = true;
                    try {
                        s.replace(0, s.length(), formatted);
                    } finally {
                        mFormatting = false;
                    }
                }
            }
        });
        if (!hasNativeWeather && !widgetHasNativeWeather(tv)) {
            registerWeatherContentObserver(tv);
        }
    }

    private static void attachMinuteTickWatcher(final TextView minuteTv, final TextView dateTv) {
        if (minuteTv == null || dateTv == null) return;
        if (widgetHasNativeWeather(dateTv)) return;
        Object tag = minuteTv.getTag(0x7e000008);
        if (tag != null) return;
        minuteTv.setTag(0x7e000008, Boolean.TRUE);
        minuteTv.addTextChangedListener(new android.text.TextWatcher() {
            @Override
            public void beforeTextChanged(CharSequence s, int start, int count, int after) {}
            @Override
            public void onTextChanged(CharSequence s, int start, int before, int count) {}
            @Override
            public void afterTextChanged(android.text.Editable s) {
                updateWidgetDateWeather(dateTv);
            }
        });
    }

    private static void updateWidgetDateWeather(final TextView tv) {
        if (tv == null) return;
        tv.post(new Runnable() {
            @Override
            public void run() {
                try {
                    if (widgetHasNativeWeather(tv)) return;
                    CharSequence cur = tv.getText();
                    if (cur == null || cur.length() == 0) return;
                    String orig = cur.toString();
                    int dotIdx = orig.indexOf(" · ");
                    String baseDate = dotIdx >= 0 ? orig.substring(0, dotIdx).trim() : orig;
                    String fixed = expandRussianMonth(lowercaseRussianDates(baseDate));
                    String weather = getCachedWeatherSummary(tv.getContext());
                    String target = (weather != null && !weather.isEmpty()) ? fixed + "  ·  " + weather : fixed;
                    boolean isAod = isAodView(tv);
                    boolean needsUpdate = !orig.equals(target) || !(tv.getText() instanceof Spanned);
                    Object lastAod = tv.getTag(0x7e00000c);
                    if ((lastAod instanceof Boolean && (Boolean) lastAod != isAod) || lastAod == null) {
                        needsUpdate = true;
                    }
                    if (needsUpdate) {
                        CharSequence formatted = formatWeatherSpannable(target, isAod);
                        tv.setTag(0x7e00000c, isAod);
                        tv.setText(formatted);
                    }
                } catch (Throwable ignored) {}
            }
        });
    }

    private static void registerWeatherContentObserver(final TextView tv) {
        if (tv == null) return;
        if (widgetHasNativeWeather(tv)) return;
        Object obsTag = tv.getTag(0x7e000009);
        if (obsTag != null) return;
        tv.setTag(0x7e000009, Boolean.TRUE);

        try {
            final Context ctx = tv.getContext();
            if (ctx == null) return;
            final Uri uri = Uri.parse("content://com.oneplus.weather.ContentProvider/data");
            final WeakReference<TextView> tvRef = new WeakReference<>(tv);
            final ContentObserver observer = new ContentObserver(new Handler(Looper.getMainLooper())) {
                @Override
                public void onChange(boolean selfChange, Uri uri) {
                    sLastWeatherFetchTime = 0L;
                    TextView target = tvRef.get();
                    if (target != null) {
                        updateWidgetDateWeather(target);
                    }
                }
            };
            ctx.getContentResolver().registerContentObserver(uri, true, observer);
            tv.addOnAttachStateChangeListener(new View.OnAttachStateChangeListener() {
                @Override
                public void onViewAttachedToWindow(View v) {}

                @Override
                public void onViewDetachedFromWindow(View v) {
                    try {
                        ctx.getContentResolver().unregisterContentObserver(observer);
                    } catch (Throwable ignored) {}
                    v.removeOnAttachStateChangeListener(this);
                    v.setTag(0x7e000009, null);
                }
            });
        } catch (Throwable ignored) {}
    }

    private static volatile Typeface sSymbols1Typeface = null;
    private static volatile Typeface sSymbols2Typeface = null;
    private static volatile boolean sSymbols1Attempted = false;
    private static volatile boolean sSymbols2Attempted = false;

    private static synchronized Typeface getSymbols1Typeface() {
        if (!sSymbols1Attempted) {
            sSymbols1Attempted = true;
            try {
                File f = new File("/system/fonts/NotoSansSymbols-Regular-Subsetted.ttf");
                if (f.exists()) {
                    sSymbols1Typeface = Typeface.createFromFile(f);
                }
            } catch (Throwable t) {
                Log.w(TAG, "[FontHook] Failed loading NotoSansSymbols-Regular-Subsetted: " + t);
            }
        }
        return sSymbols1Typeface;
    }

    private static synchronized Typeface getSymbols2Typeface() {
        if (!sSymbols2Attempted) {
            sSymbols2Attempted = true;
            try {
                File f = new File("/system/fonts/NotoSansSymbols-Regular-Subsetted2.ttf");
                if (f.exists()) {
                    sSymbols2Typeface = Typeface.createFromFile(f);
                }
            } catch (Throwable t) {
                Log.w(TAG, "[FontHook] Failed loading NotoSansSymbols-Regular-Subsetted2: " + t);
            }
        }
        return sSymbols2Typeface;
    }

    private static volatile Typeface sNerdFontTypeface = null;
    private static volatile boolean sNerdFontAttempted = false;

    private static synchronized Typeface getNerdFontTypeface() {
        if (!sNerdFontAttempted) {
            sNerdFontAttempted = true;
            try {
                File f = new File("/system/fonts/SymbolsNerdFont-Regular.ttf");
                if (f.exists()) {
                    sNerdFontTypeface = Typeface.createFromFile(f);
                }
            } catch (Throwable t) {
                Log.w(TAG, "[FontHook] Failed loading SymbolsNerdFont: " + t);
            }
        }
        return sNerdFontTypeface;
    }

    private static boolean isAodView(View view) {
        if (view == null) return false;
        Object directTag = view.getTag(0x7e00000b);
        if (directTag instanceof Boolean) return (Boolean) directTag;

        Context ctx = view.getContext();
        if (ctx != null && ctx.getPackageName() != null && ctx.getPackageName().contains("egview")) {
            view.setTag(0x7e00000b, Boolean.TRUE);
            return true;
        }

        boolean aod = false;
        View cur = view;
        while (cur != null) {
            String cname = cur.getClass().getName();
            if (cname.contains("egview") || cname.contains("Aod") || cname.contains("AOD")) {
                aod = true;
                break;
            }
            if (cur.getParent() instanceof View) {
                cur = (View) cur.getParent();
            } else {
                break;
            }
        }
        if (aod || view.isAttachedToWindow()) {
            view.setTag(0x7e00000b, aod);
        }
        return aod;
    }

    // Solid 2D Flat Weather Glyphs from SymbolsNerdFont-Regular.ttf (Material Design Icons & FontAwesome)
    private static final String GLYPH_SUN = new String(Character.toChars(0xf0599)); // md-weather_sunny (solid)
    private static final String GLYPH_MOON = new String(Character.toChars(0xf0594)); // md-weather_night (solid crescent)
    private static final String GLYPH_SUN_CLOUD = new String(Character.toChars(0xf0595)); // md-weather_partly_cloudy (solid)
    private static final String GLYPH_MOON_CLOUD = new String(Character.toChars(0xf0f31)); // md-weather_night_partly_cloudy (solid)
    private static final String GLYPH_CLOUD = "\uf0c2"; // fa-cloud (100% solid filled)
    private static final String GLYPH_RAIN = new String(Character.toChars(0xf0597)); // md-weather_rainy (solid)
    private static final String GLYPH_STORM = new String(Character.toChars(0xf067e)); // md-weather_lightning_rainy (solid)
    private static final String GLYPH_SNOW = new String(Character.toChars(0xf0598)); // md-weather_snowy (solid)

    private static boolean containsWeatherGlyph(CharSequence s) {
        if (s == null || s.length() == 0) return false;
        for (int i = 0; i < s.length(); ) {
            int cp = Character.codePointAt(s, i);
            if (cp == 0xf0599 || cp == 0xf0594 || cp == 0xf0595 || cp == 0xf0f31 ||
                cp == 0xf0c2 || cp == 0xf0597 || cp == 0xf067e || cp == 0xf0598 ||
                cp == 0xf0590 || cp == 0xf0593 || cp == 0xe379 ||
                cp == 0x2600 || cp == 0x263d || cp == 0x263e || cp == 0x26c5 ||
                cp == 0x2601 || cp == 0x26c6 || cp == 0x2614 || cp == 0x26c8 ||
                cp == 0x26a1 || cp == 0x2744 || cp == 0x1F319 ||
                (cp >= 0x1F324 && cp <= 0x1F32B)) {
                return true;
            }
            i += Character.charCount(cp);
        }
        return false;
    }

    private static CharSequence formatWeatherSpannable(String fullText) {
        return formatWeatherSpannable(fullText, false);
    }

    private static CharSequence formatWeatherSpannable(String fullText, boolean isAod) {
        if (fullText == null || fullText.isEmpty()) return fullText;
        if (!containsWeatherGlyph(fullText)) {
            return fullText;
        }

        // Normalize legacy emojis and standard unicode characters to solid Nerd Font glyphs
        String normalized = fullText
            .replace("☀️", GLYPH_SUN)
            .replace("\u2600", GLYPH_SUN)
            .replace("🌙", GLYPH_MOON)
            .replace("\u263d", GLYPH_MOON)
            .replace("\u263e", GLYPH_MOON)
            .replace("⛅", GLYPH_SUN_CLOUD)
            .replace("\u26c5", GLYPH_SUN_CLOUD)
            .replace("☁️", GLYPH_CLOUD)
            .replace("☁", GLYPH_CLOUD)
            .replace("\u2601", GLYPH_CLOUD)
            .replace("🌧️", GLYPH_RAIN)
            .replace("🌧", GLYPH_RAIN)
            .replace("\u26c6", GLYPH_RAIN)
            .replace("\u2614", GLYPH_RAIN)
            .replace("⛈️", GLYPH_STORM)
            .replace("⛈", GLYPH_STORM)
            .replace("\u26c8", GLYPH_STORM)
            .replace("\u26a1", GLYPH_STORM)
            .replace("❄️", GLYPH_SNOW)
            .replace("❄", GLYPH_SNOW)
            .replace("\u2744", GLYPH_SNOW)
            .replace("🌫️", GLYPH_CLOUD)
            .replace("🌫", GLYPH_CLOUD)
            .replace("\uFE0F", "");

        SpannableStringBuilder ssb = new SpannableStringBuilder(normalized);
        Typeface sym1Tf = getSymbols1Typeface();
        Typeface sym2Tf = getSymbols2Typeface();
        Typeface nerdTf = getNerdFontTypeface();

        for (int i = 0; i < ssb.length(); ) {
            int cp = Character.codePointAt(ssb, i);
            int charCount = Character.charCount(cp);
            int color = 0;
            Typeface tf = null;

            if (cp == 0xf0599 || cp == 0x2600) { // Sun
                tf = nerdTf != null ? nerdTf : sym2Tf;
                color = isAod ? 0xFFCA8A04 : 0xFFFFB300;
            } else if (cp == 0xf0594 || cp == 0x263d || cp == 0x263e) { // Crescent Moon
                tf = nerdTf != null ? nerdTf : sym1Tf;
                color = isAod ? 0xFFCA9C1E : 0xFFFFD027;
            } else if (cp == 0xf0595 || cp == 0x26c5) { // Sun behind cloud
                tf = nerdTf != null ? nerdTf : sym2Tf;
                color = isAod ? 0xFFCA8A04 : 0xFFFFC107;
            } else if (cp == 0xf0f31 || cp == 0xe379) { // Moon behind cloud
                tf = nerdTf != null ? nerdTf : sym1Tf;
                color = isAod ? 0xFFCA9C1E : 0xFFFFD027;
            } else if (cp == 0xf0c2 || cp == 0x2601 || cp == 0xf0590) { // Solid Cloud
                tf = (nerdTf != null) ? nerdTf : sym2Tf;
                color = isAod ? 0xFFA1A1AA : 0xFFE2E8F0;
            } else if (cp == 0xf0597 || cp == 0x26c6 || cp == 0x2614) { // Rain cloud
                tf = nerdTf != null ? nerdTf : sym1Tf;
                color = isAod ? 0xFF0284C7 : 0xFF38BDF8;
            } else if (cp == 0xf067e || cp == 0xf0593 || cp == 0x26c8 || cp == 0x26a1) { // Thunderstorm cloud
                tf = nerdTf != null ? nerdTf : sym1Tf;
                color = isAod ? 0xFFCA8A04 : 0xFFFACC15;
            } else if (cp == 0xf0598 || cp == 0x2744) { // Snowflake
                tf = nerdTf != null ? nerdTf : sym2Tf;
                color = isAod ? 0xFF7DD3FC : 0xFFBAE6FD;
            }

            if (color != 0 || tf != null) {
                int end = i + charCount;
                if (color != 0) {
                    ssb.setSpan(new ForegroundColorSpan(color), i, end, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
                }
                if (tf != null) {
                    ssb.setSpan(new TypefaceSpan(tf), i, end, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE);
                }
            }
            i += charCount;
        }
        return ssb;
    }

    private static boolean widgetHasNativeWeather(View view) {
        if (view == null) return false;
        Object directTag = view.getTag(0x7e00000a);
        if (directTag instanceof Boolean) return (Boolean) directTag;

        View parent = view;
        android.appwidget.AppWidgetHostView hostView = null;
        while (parent != null) {
            if (parent instanceof android.appwidget.AppWidgetHostView) {
                hostView = (android.appwidget.AppWidgetHostView) parent;
                break;
            }
            if (parent.getParent() instanceof View) {
                parent = (View) parent.getParent();
            } else {
                break;
            }
        }
        if (hostView == null) return false;
        Object cached = hostView.getTag(0x7e00000a);
        if (cached instanceof Boolean) {
            boolean res = (Boolean) cached;
            view.setTag(0x7e00000a, res);
            return res;
        }
        boolean hasNative = hasWeatherViewsRecursive(hostView, 0);
        hostView.setTag(0x7e00000a, hasNative);
        view.setTag(0x7e00000a, hasNative);
        return hasNative;
    }

    private static boolean hasWeatherViewsRecursive(ViewGroup vg, int depth) {
        if (vg == null || depth > 8) return false;
        int count = vg.getChildCount();
        for (int i = 0; i < count; i++) {
            View child = vg.getChildAt(i);
            if (child == null) continue;
            int id = child.getId();
            if (id != View.NO_ID) {
                String name = getViewResourceEntryNameFast(child);
                if (name != null) {
                    if (name.contains("weather") || "weather_des".equals(name) || "iv_weather_type".equals(name) || "layout_weather".equals(name)) {
                        return true;
                    }
                }
            }
            if (child instanceof ViewGroup) {
                if (hasWeatherViewsRecursive((ViewGroup) child, depth + 1)) {
                    return true;
                }
            }
        }
        return false;
    }

    private static String getViewResourceEntryNameFast(View v) {
        if (v == null || v.getId() == View.NO_ID) return null;
        try {
            return v.getResources().getResourceEntryName(v.getId());
        } catch (Throwable ignored) {
            return null;
        }
    }

    private static volatile String sCachedWeatherSummary = null;
    private static volatile long sLastWeatherFetchTime = 0L;

    private static String getWeatherGlyph(int code, String name, boolean isDay) {
        // Priority 1: OnePlus / Oppo official weather type codes (from observe_weather)
        switch (code) {
            case 1001: // Clear / Sunny (raw codes 0, 54, 55)
            case 0:    // Sunny day
            case 54:   // Sunny / Clear night
            case 55:   // Mostly sunny / Clear night
                return isDay ? GLYPH_SUN : GLYPH_MOON;

            case 1003: // Partly cloudy (raw codes 56, 57, 58)
            case 56:
            case 57:
            case 58:
                return isDay ? GLYPH_SUN_CLOUD : GLYPH_MOON_CLOUD;

            case 1006: // Cloudy / Overcast (raw codes 1, 2, 3, 8, 9)
            case 1:
            case 2:
            case 3:
            case 8:
            case 9:
                return GLYPH_CLOUD;

            case 1005: // Light rain / Showers (raw codes 4, 6, 7)
            case 1008: // Heavy rain / Storm (raw codes 5, 10..16)
            case 4: case 5: case 6: case 7:
            case 10: case 11: case 12: case 13: case 14: case 15: case 16:
                return GLYPH_RAIN;

            case 1014: // Thunderstorm (raw codes 17..21, 23)
            case 17: case 18: case 19: case 20: case 21: case 23:
                return GLYPH_STORM;

            case 1011: // Light snow
            case 1012: // Heavy snow / blizzard
            case 1013: // Sleet / freezing rain
            case 1015: // Hail
            case 22: case 24: case 25: case 26: case 27: case 28: case 29: case 30: case 31: case 32: case 33: case 34: case 35: case 36:
                return GLYPH_SNOW;

            case 1010: // Dust / Sand
            case 1016: // Haze
            case 1017: // Fog
            case 1019: // Wind
            case 37: case 38: case 39: case 40: case 41: case 42: case 43: case 44: case 45: case 46: case 47: case 48: case 49: case 50: case 51: case 52: case 53:
                return GLYPH_CLOUD;

            case 1018: // Typhoon / Tornado
            case 60: case 61: case 62: case 63: case 64: case 65: case 66: case 67:
                return GLYPH_STORM;
        }

        // Priority 2: Text description fallback (only for unrecognized codes)
        if (name != null) {
            String lower = name.toLowerCase(Locale.ROOT);
            if (lower.contains("дожд") || lower.contains("rain") || lower.contains("ливень")) return GLYPH_RAIN;
            if (lower.contains("гроз") || lower.contains("storm") || lower.contains("гроза")) return GLYPH_STORM;
            if (lower.contains("снег") || lower.contains("snow") || lower.contains("метель")) return GLYPH_SNOW;
            if (lower.contains("туман") || lower.contains("fog") || lower.contains("мгла")) return GLYPH_CLOUD;
            if (lower.contains("пасмур") || lower.contains("overcast")) return GLYPH_CLOUD;
            if (lower.contains("ясно") || lower.contains("солн") || lower.contains("clear") || lower.contains("sun")) return isDay ? GLYPH_SUN : GLYPH_MOON;
            if (lower.contains("облач") || lower.contains("cloud")) return isDay ? GLYPH_SUN_CLOUD : GLYPH_MOON_CLOUD;
        }
        return isDay ? GLYPH_SUN_CLOUD : GLYPH_MOON_CLOUD;
    }

    private static void launchDeskClock(Context ctx) {
        if (ctx == null) return;
        try {
            Intent intent = ctx.getPackageManager().getLaunchIntentForPackage("com.oneplus.deskclock");
            if (intent == null) {
                intent = ctx.getPackageManager().getLaunchIntentForPackage("com.coloros.alarmclock");
            }
            if (intent != null) {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                ctx.startActivity(intent);
            }
        } catch (Throwable t) {
            Log.w(TAG, "[FontHook] Failed launching deskclock: " + t);
        }
    }

    private static void launchCalendar(Context ctx) {
        if (ctx == null) return;
        try {
            Intent intent = ctx.getPackageManager().getLaunchIntentForPackage("com.google.android.calendar");
            if (intent == null) {
                intent = ctx.getPackageManager().getLaunchIntentForPackage("com.coloros.calendar");
            }
            if (intent != null) {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                ctx.startActivity(intent);
            }
        } catch (Throwable t) {
            Log.w(TAG, "[FontHook] Failed launching calendar: " + t);
        }
    }

    private static void launchWeather(Context ctx) {
        if (ctx == null) return;
        try {
            Intent intent = ctx.getPackageManager().getLaunchIntentForPackage("net.oneplus.weather");
            if (intent == null) {
                intent = new Intent();
                intent.setComponent(new ComponentName("net.oneplus.weather", "com.oplus.weather.main.view.WeatherMainActivity"));
            }
            if (intent != null) {
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                ctx.startActivity(intent);
            }
        } catch (Throwable t) {
            Log.w(TAG, "[FontHook] Failed launching weather: " + t);
        }
    }

    private static String getCachedWeatherSummary(Context context) {
        long now = android.os.SystemClock.elapsedRealtime();
        if (now - sLastWeatherFetchTime < 60_000L) {
            return sCachedWeatherSummary;
        }
        if (context == null) return sCachedWeatherSummary;
        sLastWeatherFetchTime = now;
        try {
            Uri[] candidateUris = new Uri[] {
                Uri.parse("content://com.oneplus.weather.ContentProvider/data"),
                Uri.parse("content://com.coloros.weather.service.provider.data"),
                Uri.parse("content://com.oplus.weather.service.provider.data")
            };
            for (Uri uri : candidateUris) {
                try (Cursor c = context.getContentResolver().query(uri, null, null, null, null)) {
                    if (c != null && c.moveToFirst()) {
                        int code = -1;
                        int colCode = c.getColumnIndex("weather_code");
                        if (colCode == -1 && c.getColumnCount() > 2) colCode = 2;
                        if (colCode != -1) {
                            try {
                                String codeStr = c.getString(colCode);
                                if (codeStr != null) code = Integer.parseInt(codeStr.trim());
                            } catch (Throwable ignored) {}
                        }

                        int colTemp = c.getColumnIndex("temp");
                        if (colTemp == -1 && c.getColumnCount() > 3) colTemp = 3;
                        String temp = (colTemp != -1) ? c.getString(colTemp) : null;

                        int colName = c.getColumnIndex("weather_name");
                        if (colName == -1 && c.getColumnCount() > 6) colName = 6;
                        String name = (colName != -1) ? c.getString(colName) : null;

                        boolean isDay = true;
                        int colDay = c.getColumnIndex("is_day");
                        if (colDay == -1 && c.getColumnCount() > 9) colDay = 9;
                        try {
                            String dayStr = (colDay != -1) ? c.getString(colDay) : null;
                            if (dayStr != null && !dayStr.trim().isEmpty()) {
                                dayStr = dayStr.trim();
                                if ("false".equalsIgnoreCase(dayStr) || "0".equals(dayStr) || "no".equalsIgnoreCase(dayStr)) {
                                    isDay = false;
                                }
                            } else {
                                int hour = java.util.Calendar.getInstance().get(java.util.Calendar.HOUR_OF_DAY);
                                if (hour < 6 || hour >= 18) {
                                    isDay = false;
                                }
                            }
                        } catch (Throwable ignored) {}

                        if (temp != null && !temp.isEmpty()) {
                            String glyph = getWeatherGlyph(code, name, isDay);
                            sCachedWeatherSummary = glyph + " " + temp + "°";
                            return sCachedWeatherSummary;
                        }
                    }
                } catch (Throwable ignored) {}
            }
        } catch (Throwable t) {
            sCachedWeatherSummary = null;
        }
        return sCachedWeatherSummary;
    }

    private void hookAodNotificationFiltering(final ClassLoader cl) {
        if (cl == null) return;
        try {
            Class<?> aodNotifServiceCls = XposedHelpers.findClassIfExists(
                "com.oplusos.systemui.aod.common.AodNotificationListenerService", cl
            );
            if (aodNotifServiceCls != null) {
                XC_MethodHook filterResultHook = new XC_MethodHook() {
                    @Override
                    protected void afterHookedMethod(MethodHookParam param) throws Throwable {
                        StatusBarNotification[] raw = (StatusBarNotification[]) param.getResult();
                        if (raw == null || raw.length == 0) return;
                        List<StatusBarNotification> filtered = new ArrayList<>(raw.length);
                        for (StatusBarNotification sbn : raw) {
                            if (shouldKeepAodNotification(sbn, cl)) {
                                filtered.add(sbn);
                            }
                        }
                        param.setResult(filtered.toArray(new StatusBarNotification[0]));
                    }
                };

                try {
                    XposedHelpers.findAndHookMethod(
                        aodNotifServiceCls,
                        "getActiveNotificationsWithFilter",
                        filterResultHook
                    );
                } catch (Throwable ignored) {}

                try {
                    XposedHelpers.findAndHookMethod(
                        aodNotifServiceCls,
                        "getActiveNotifications",
                        filterResultHook
                    );
                } catch (Throwable ignored) {}

                Class<?> rankingMapCls = XposedHelpers.findClassIfExists(
                    "android.service.notification.NotificationListenerService$RankingMap", cl
                );

                if (rankingMapCls != null) {
                    try {
                        XposedHelpers.findAndHookMethod(
                            aodNotifServiceCls,
                            "getActiveNotifications",
                            StatusBarNotification.class,
                            rankingMapCls,
                            filterResultHook
                        );
                    } catch (Throwable ignored) {}

                    try {
                        // Suppress posting ongoing / foreground / media notifications to AOD listeners
                        XposedHelpers.findAndHookMethod(
                            aodNotifServiceCls,
                            "onNotificationPosted",
                            StatusBarNotification.class,
                            rankingMapCls,
                            new XC_MethodHook() {
                                @Override
                                protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                                    StatusBarNotification sbn = (StatusBarNotification) param.args[0];
                                    if (!shouldKeepAodNotification(sbn, cl)) {
                                        param.setResult(null);
                                    }
                                }
                            }
                        );
                    } catch (Throwable ignored) {}
                }

                try {
                    XposedHelpers.findAndHookMethod(
                        aodNotifServiceCls,
                        "onNotificationPosted",
                        StatusBarNotification.class,
                        new XC_MethodHook() {
                            @Override
                            protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                                StatusBarNotification sbn = (StatusBarNotification) param.args[0];
                                if (!shouldKeepAodNotification(sbn, cl)) {
                                    param.setResult(null);
                                }
                            }
                        }
                    );
                } catch (Throwable ignored) {}

                XposedBridge.log("[FontHook] Hooked AodNotificationListenerService filtering (Vector & Spotify AOD fix)");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed hooking AodNotificationListenerService: " + t);
        }
    }

    private static boolean isMediaNotification(Notification n) {
        if (n == null) return false;
        try {
            Object res = XposedHelpers.callMethod(n, "isMediaNotification");
            if (res instanceof Boolean && (Boolean) res) {
                return true;
            }
        } catch (Throwable ignored) {}
        if (n.extras != null) {
            if (n.extras.containsKey(Notification.EXTRA_MEDIA_SESSION)) {
                return true;
            }
            String template = n.extras.getString(Notification.EXTRA_TEMPLATE);
            if (template != null && template.contains("MediaStyle")) {
                return true;
            }
        }
        return false;
    }

    private static boolean shouldKeepAodNotification(StatusBarNotification sbn, ClassLoader cl) {
        if (sbn == null) return false;
        Notification n = sbn.getNotification();
        if (n == null) return false;

        // 1. Ongoing / Foreground service filter (fixes Vector phantom notification)
        if (sbn.isOngoing()) return false;
        int flags = n.flags;
        if ((flags & Notification.FLAG_ONGOING_EVENT) != 0) return false;
        if ((flags & Notification.FLAG_FOREGROUND_SERVICE) != 0) return false;
        if ((flags & Notification.FLAG_NO_CLEAR) != 0) return false;

        String pkg = sbn.getPackageName();
        if (pkg != null) {
            // 2. Media notification filter (fixes Spotify duplicate icon when AOD player is active)
            if (pkg.contains("spotify") || "com.spotify.music".equals(pkg)) {
                if (isMediaNotification(n) || sbn.isOngoing() || (flags & Notification.FLAG_NO_CLEAR) != 0) {
                    return false;
                }
            }
        }

        if (isMediaNotification(n)) return false;

        // Check if current active media session via NotificationMediaHelper
        try {
            Class<?> mediaHelperCls = XposedHelpers.findClassIfExists(
                "com.oplusos.systemui.aod.aodclock.helper.NotificationMediaHelper", cl
            );
            if (mediaHelperCls != null) {
                Object helper = XposedHelpers.callStaticMethod(mediaHelperCls, "getInstance");
                if (helper != null) {
                    Boolean isMedia = (Boolean) XposedHelpers.callMethod(helper, "isCurrentMediaSessionNotification", sbn.getKey());
                    if (Boolean.TRUE.equals(isMedia)) {
                        return false;
                    }
                }
            }
        } catch (Throwable ignored) {}

        // Suppress non-user alerts (service / transport / status)
        if (Notification.CATEGORY_SERVICE.equals(n.category) ||
            Notification.CATEGORY_TRANSPORT.equals(n.category) ||
            Notification.CATEGORY_STATUS.equals(n.category)) {
            return false;
        }

        return true;
    }

    private static class ClockViewHolder {
        ViewGroup container;
        ViewGroup clockGroup;
        TextView day;
        TextView weather;
        TextView hour;
        TextView colon;
        TextView minute;
        TextView date;
    }

    private static ClockViewHolder scanWidgetViews(ViewGroup root) {
        ClockViewHolder holder = new ClockViewHolder();
        scanWidgetViewsInternal(root, holder);
        return holder;
    }

    private static void scanWidgetViewsInternal(View root, ClockViewHolder holder) {
        if (root == null) return;
        if (root instanceof TextView) {
            TextView tv = (TextView) root;
            int id = tv.getId();
            if (id != View.NO_ID) {
                String name = getViewResourceEntryName(tv);
                if (name != null) {
                    if ("day_text".equals(name) || "day_of_week".equals(name) || "local_week_info".equals(name)) {
                        holder.day = tv;
                    } else if ("weather_des".equals(name)) {
                        holder.weather = tv;
                    } else if ("clock_hour".equals(name) || "time_clock_hour".equals(name) || "local_hour_txt".equals(name)) {
                        holder.hour = tv;
                    } else if ("clock_colon".equals(name) || "time_clock_colon".equals(name) || "local_colon_txt".equals(name)) {
                        holder.colon = tv;
                    } else if ("clock_minute".equals(name) || "time_clock_minute".equals(name) || "local_minutes_txt".equals(name)) {
                        holder.minute = tv;
                    } else if ("date_text".equals(name) || "day_of_month".equals(name) || "local_date_info_txt".equals(name) || "local_date_info".equals(name)) {
                        holder.date = tv;
                    }
                }
            }
        } else if (root instanceof ViewGroup) {
            ViewGroup vg = (ViewGroup) root;
            if (vg.getChildCount() == 3) {
                // Clock widget: child 0 = day, child 1 = clock_group, child 2 = date
                if (vg.getChildAt(0) instanceof TextView &&
                    vg.getChildAt(1) instanceof ViewGroup &&
                    vg.getChildAt(2) instanceof TextView) {
                    if (holder.container == null) holder.container = vg;
                    if (holder.day == null) holder.day = (TextView) vg.getChildAt(0);
                    if (holder.clockGroup == null) holder.clockGroup = (ViewGroup) vg.getChildAt(1);
                    if (holder.date == null) holder.date = (TextView) vg.getChildAt(2);
                }
                // Weather clock widget: child 0 = date, child 1 = weather_des, child 2 = clock_group
                else if (vg.getChildAt(0) instanceof TextView &&
                         vg.getChildAt(1) instanceof TextView &&
                         vg.getChildAt(2) instanceof ViewGroup) {
                    if (holder.container == null) holder.container = vg;
                    if (holder.date == null) holder.date = (TextView) vg.getChildAt(0);
                    if (holder.weather == null) holder.weather = (TextView) vg.getChildAt(1);
                    if (holder.clockGroup == null) holder.clockGroup = (ViewGroup) vg.getChildAt(2);
                }
            }
            if (vg.getChildCount() == 3 &&
                vg.getChildAt(0) instanceof TextView &&
                vg.getChildAt(1) instanceof TextView &&
                vg.getChildAt(2) instanceof TextView) {
                TextView c0 = (TextView) vg.getChildAt(0);
                TextView c1 = (TextView) vg.getChildAt(1);
                TextView c2 = (TextView) vg.getChildAt(2);
                CharSequence t1 = c1.getText();
                if (t1 != null) {
                    String s = t1.toString();
                    if (s.contains(":") || s.contains("∶") || s.indexOf('\ua789') >= 0) {
                        if (holder.hour == null) holder.hour = c0;
                        if (holder.colon == null) holder.colon = c1;
                        if (holder.minute == null) holder.minute = c2;
                    }
                } else {
                    if (holder.hour == null) holder.hour = c0;
                    if (holder.colon == null) holder.colon = c1;
                    if (holder.minute == null) holder.minute = c2;
                }
            }
            int count = vg.getChildCount();
            for (int i = 0; i < count; i++) {
                scanWidgetViewsInternal(vg.getChildAt(i), holder);
            }
        }
    }

    private void hookCameraLockscreenReview(ClassLoader cl) {
        if (cl == null) return;
        try {
            Class<?> cameraManager3Class = XposedHelpers.findClassIfExists("com.oplus.camera.CameraManager$3", cl);
            if (cameraManager3Class != null) {
                hookAllMethods(cameraManager3Class, "a", new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args == null || param.args.length != 1 || param.args[0] == null) {
                            return;
                        }
                        if (!"com.oplus.camera.ui.control.a.a.a".equals(param.args[0].getClass().getName())) {
                            return;
                        }
                        interceptCameraThumbnailClick(param);
                    }
                });
                XposedBridge.log("[FontHook] Hooked CameraManager$3.a for lockscreen review");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed hooking CameraManager$3.a: " + t);
        }

        try {
            Class<?> cameraManager31Class = XposedHelpers.findClassIfExists("com.oplus.camera.CameraManager$3$1", cl);
            if (cameraManager31Class != null) {
                hookAllMethods(cameraManager31Class, "a", new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args == null || param.args.length != 1 || param.args[0] == null) {
                            return;
                        }
                        if (!"com.oplus.camera.ui.control.a.a.a".equals(param.args[0].getClass().getName())) {
                            return;
                        }
                        interceptCameraThumbnailClick(param);
                    }
                });
                XposedBridge.log("[FontHook] Hooked CameraManager$3$1.a for lockscreen review");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed hooking CameraManager$3$1.a: " + t);
        }

        try {
            Class<?> galleryHelperClass = XposedHelpers.findClassIfExists("com.oplus.camera.helper.GalleryHelper", cl);
            if (galleryHelperClass != null) {
                hookAllMethods(galleryHelperClass, "a", new XC_MethodHook() {
                    @Override
                    protected void beforeHookedMethod(MethodHookParam param) throws Throwable {
                        if (param.args == null || param.args.length != 5) {
                            return;
                        }
                        Object activityObj = XposedHelpers.getObjectField(param.thisObject, "d");
                        if (activityObj instanceof Activity) {
                            Activity act = (Activity) activityObj;
                            KeyguardManager km = (KeyguardManager) act.getSystemService(Context.KEYGUARD_SERVICE);
                            if (km != null && km.isKeyguardLocked()) {
                                param.setResult(false);
                            }
                        }
                    }
                });
                XposedBridge.log("[FontHook] Hooked GalleryHelper.a lockscreen guard");
            }
        } catch (Throwable t) {
            XposedBridge.log("[FontHook] Failed hooking GalleryHelper.a: " + t);
        }
    }

    private static void interceptCameraThumbnailClick(XC_MethodHook.MethodHookParam param) {
        try {
            Object listenerInstance = param.thisObject;
            if (listenerInstance == null) return;

            Object cameraManager = null;
            try {
                cameraManager = XposedHelpers.getObjectField(listenerInstance, "this$0");
            } catch (Throwable ignored) {}
            if (cameraManager == null) {
                try {
                    cameraManager = XposedHelpers.getObjectField(listenerInstance, "a");
                } catch (Throwable ignored) {}
            }
            if (cameraManager == null) return;

            Activity activity = null;
            try {
                activity = (Activity) XposedHelpers.callMethod(cameraManager, "y_");
            } catch (Throwable ignored) {}
            if (activity == null) {
                try {
                    activity = (Activity) XposedHelpers.getObjectField(cameraManager, "H");
                } catch (Throwable ignored) {}
            }
            if (activity == null) return;

            final KeyguardManager km = (KeyguardManager) activity.getSystemService(Context.KEYGUARD_SERVICE);
            if (km == null || !km.isKeyguardLocked()) {
                return;
            }

            // Keyguard is locked: suppress direct launch to prevent crash
            param.setResult(null);

            Object aVar = param.args[0];
            Uri photoUri = null;
            String mimeType = null;
            if (aVar != null) {
                try {
                    photoUri = (Uri) XposedHelpers.callMethod(aVar, "f");
                    mimeType = (String) XposedHelpers.callMethod(aVar, "o");
                } catch (Throwable ignored) {}
            }

            final Uri targetUri = photoUri;
            final String targetMime = mimeType;
            final Activity hostActivity = activity;
            final String galleryPkg = "com.coloros.gallery3d";

            hostActivity.runOnUiThread(new Runnable() {
                @Override
                public void run() {
                    km.requestDismissKeyguard(hostActivity, new KeyguardManager.KeyguardDismissCallback() {
                        @Override
                        public void onDismissSucceeded() {
                            try {
                                if (targetUri != null) {
                                    Intent intent = new Intent("com.android.camera.action.REVIEW");
                                    intent.setDataAndType(targetUri, (targetMime != null && !targetMime.isEmpty()) ? targetMime : "image/jpeg");
                                    intent.setPackage(galleryPkg);
                                    intent.putExtra("media-from", "from_camera");
                                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_GRANT_READ_URI_PERMISSION);
                                    hostActivity.startActivity(intent);
                                } else {
                                    Intent launchIntent = hostActivity.getPackageManager().getLaunchIntentForPackage(galleryPkg);
                                    if (launchIntent != null) {
                                        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK);
                                        hostActivity.startActivity(launchIntent);
                                    }
                                }
                            } catch (Throwable t1) {
                                try {
                                    Intent fallback = new Intent(Intent.ACTION_VIEW);
                                    if (targetUri != null) {
                                        fallback.setDataAndType(targetUri, (targetMime != null && !targetMime.isEmpty()) ? targetMime : "image/*");
                                    }
                                    fallback.setPackage(galleryPkg);
                                    fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_GRANT_READ_URI_PERMISSION);
                                    hostActivity.startActivity(fallback);
                                } catch (Throwable ignored) {}
                            }
                        }

                        @Override
                        public void onDismissCancelled() {}

                        @Override
                        public void onDismissError() {}
                    });
                }
            });
        } catch (Throwable ignored) {}
    }

}
