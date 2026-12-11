package com.neocore.bypasscharge;

import android.graphics.drawable.Icon;
import android.service.quicksettings.Tile;
import android.service.quicksettings.TileService;
import android.util.Log;

import java.io.BufferedReader;
import java.io.File;
import java.io.FileInputStream;
import java.io.FileOutputStream;
import java.io.InputStreamReader;
import java.nio.charset.StandardCharsets;

public class BypassTileService extends TileService {
    private static final String TAG = "BypassTileService";
    private static final String SYSFS_NODE = "/sys/class/oplus_chg/battery/mmi_charging_enable";

    private static final String VALUE_BYPASS_ACTIVE = "0";
    private static final String VALUE_BYPASS_INACTIVE = "1";

    @Override
    public void onStartListening() {
        super.onStartListening();
        updateTileState();
    }

    @Override
    public void onClick() {
        super.onClick();
        Tile tile = getQsTile();
        if (tile == null) {
            return;
        }

        int currentState = readBypassState();
        if (currentState == -1) {
            updateTileState();
            return;
        }

        boolean targetBypassActive = (currentState == 1);
        String targetValue = targetBypassActive ? VALUE_BYPASS_ACTIVE : VALUE_BYPASS_INACTIVE;

        boolean writeSuccess = writeBypassState(targetValue);
        if (!writeSuccess) {
            Log.e(TAG, "Failed to write state: " + targetValue + " to " + SYSFS_NODE);
        }

        updateTileState();
    }

    @Override
    public void onTileAdded() {
        super.onTileAdded();
        updateTileState();
    }

    private int readBypassState() {
        File file = new File(SYSFS_NODE);
        if (!file.exists()) {
            Log.w(TAG, "Sysfs node absent: " + SYSFS_NODE);
            return -1;
        }

        try (BufferedReader reader = new BufferedReader(
                new InputStreamReader(new FileInputStream(file), StandardCharsets.UTF_8))) {
            String line = reader.readLine();
            if (line != null) {
                line = line.trim();
                if (VALUE_BYPASS_ACTIVE.equals(line)) return 0;
                if (VALUE_BYPASS_INACTIVE.equals(line)) return 1;
            }
        } catch (Exception e) {
            Log.w(TAG, "Direct sysfs read failed, invoking root fallback: " + e.getMessage());
            return readBypassStateRoot();
        }
        return -1;
    }

    private int readBypassStateRoot() {
        try {
            Process process = Runtime.getRuntime().exec(new String[]{"su", "-c", "cat " + SYSFS_NODE});
            try (BufferedReader reader = new BufferedReader(
                    new InputStreamReader(process.getInputStream(), StandardCharsets.UTF_8))) {
                String line = reader.readLine();
                process.waitFor();
                if (line != null) {
                    line = line.trim();
                    if (VALUE_BYPASS_ACTIVE.equals(line)) return 0;
                    if (VALUE_BYPASS_INACTIVE.equals(line)) return 1;
                }
            }
        } catch (Exception e) {
            Log.e(TAG, "Root fallback read failed: " + e.getMessage());
        }
        return -1;
    }

    private boolean writeBypassState(String value) {
        File file = new File(SYSFS_NODE);
        try (FileOutputStream fos = new FileOutputStream(file)) {
            fos.write(value.getBytes(StandardCharsets.UTF_8));
            fos.flush();
            return true;
        } catch (Exception e) {
            Log.w(TAG, "Direct sysfs write failed, invoking root fallback: " + e.getMessage());
            return writeBypassStateRoot(value);
        }
    }

    private boolean writeBypassStateRoot(String value) {
        try {
            Process process = Runtime.getRuntime().exec(new String[]{
                "su", "-c", "echo " + value + " > " + SYSFS_NODE
            });
            int exit = process.waitFor();
            return exit == 0;
        } catch (Exception e) {
            Log.e(TAG, "Root fallback write failed: " + e.getMessage());
            return false;
        }
    }

    private void updateTileState() {
        Tile tile = getQsTile();
        if (tile == null) {
            return;
        }

        int state = readBypassState();
        if (state == 0) {
            tile.setState(Tile.STATE_ACTIVE);
            tile.setLabel(getString(R.string.tile_label_active));
            tile.setSubtitle(getString(R.string.tile_subtitle_active));
            tile.setIcon(Icon.createWithResource(this, R.drawable.ic_qs_bypass_active));
        } else if (state == 1) {
            tile.setState(Tile.STATE_INACTIVE);
            tile.setLabel(getString(R.string.tile_label_inactive));
            tile.setSubtitle(getString(R.string.tile_subtitle_inactive));
            tile.setIcon(Icon.createWithResource(this, R.drawable.ic_qs_bypass_inactive));
        } else {
            tile.setState(Tile.STATE_UNAVAILABLE);
            tile.setLabel(getString(R.string.app_name));
            tile.setSubtitle(getString(R.string.tile_subtitle_unavailable));
            tile.setIcon(Icon.createWithResource(this, R.drawable.ic_qs_bypass_inactive));
        }

        tile.updateTile();
    }
}
