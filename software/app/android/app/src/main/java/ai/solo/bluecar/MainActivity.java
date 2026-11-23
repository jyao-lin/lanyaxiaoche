package ai.solo.bluecar;

import android.Manifest;
import android.app.Activity;
import android.app.AlertDialog;
import android.bluetooth.BluetoothAdapter;
import android.bluetooth.BluetoothDevice;
import android.bluetooth.BluetoothSocket;
import android.content.DialogInterface;
import android.content.pm.ActivityInfo;
import android.graphics.Color;
import android.os.Build;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.view.Gravity;
import android.view.MotionEvent;
import android.view.View;
import android.widget.Button;
import android.widget.LinearLayout;
import android.widget.TextView;

import java.io.IOException;
import java.io.OutputStream;
import java.util.ArrayList;
import java.util.Set;
import java.util.UUID;

/**
 * 蓝牙小车遥控（横屏版）
 *
 * 布局：
 *   ┌───────────────────────────────────────────────┐
 *   │ [连接]  状态：已连接           [■ 停止]        │
 *   ├──────────────────────┬────────────────────────┤
 *   │        ↑ 前进         │   ← 左转  │  → 右转    │
 *   │  （左半区·上半）       │ （右半区·左半）（右半） │
 *   │        ↓ 后退         │                        │
 *   │  （左半区·下半）       │                        │
 *   ├──────────────────────┴────────────────────────┤
 *   │ 指令日志：F 前进 …                             │
 *   └───────────────────────────────────────────────┘
 *
 * 协议：单字符 F/B/L/R/S，不需要换行；按下发方向、松手发 S。
 * 采用 Java 7 写法（匿名内部类），可用 android.jar 直接引导编译。
 */
public class MainActivity extends Activity {

    private static final UUID SPP_UUID =
            UUID.fromString("00001101-0000-1000-8000-00805F9B34FB");

    private BluetoothAdapter adapter;
    private BluetoothSocket socket;
    private OutputStream out;

    private TextView tvState;
    private TextView tvLog;
    private final Handler ui = new Handler(Looper.getMainLooper());
    private final StringBuilder logBuf = new StringBuilder();
    private volatile boolean connected = false;

    @Override
    protected void onCreate(Bundle savedInstanceState) {
        super.onCreate(savedInstanceState);
        setRequestedOrientation(ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE);
        adapter = BluetoothAdapter.getDefaultAdapter();
        setContentView(buildUi());
        requestBtPermissions();
    }

    // ================= 界面 =================
    private View buildUi() {
        LinearLayout root = new LinearLayout(this);
        root.setOrientation(LinearLayout.VERTICAL);
        root.setBackgroundColor(Color.parseColor("#101418"));
        root.setPadding(18, 14, 18, 12);

        // ---------- 顶栏：连接 / 状态 / 停止 ----------
        LinearLayout top = new LinearLayout(this);
        top.setOrientation(LinearLayout.HORIZONTAL);
        top.setGravity(Gravity.CENTER_VERTICAL);

        Button btnConnect = flatButton("连接设备", Color.parseColor("#1565C0"), 20);
        btnConnect.setLayoutParams(new LinearLayout.LayoutParams(dp(190), dp(64)));
        btnConnect.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                chooseDevice();
            }
        });
        top.addView(btnConnect);

        tvState = new TextView(this);
        tvState.setText("未连接");
        tvState.setTextSize(18);
        tvState.setTextColor(Color.parseColor("#B0BEC5"));
        tvState.setPadding(dp(16), 0, dp(16), 0);
        LinearLayout.LayoutParams stLp = new LinearLayout.LayoutParams(0, dp(64), 1f);
        top.addView(tvState, stLp);

        Button btnStop = flatButton("■ 停止", Color.parseColor("#C62828"), 24);
        btnStop.setLayoutParams(new LinearLayout.LayoutParams(dp(170), dp(64)));
        btnStop.setOnClickListener(new View.OnClickListener() {
            @Override
            public void onClick(View v) {
                send("S");
            }
        });
        top.addView(btnStop);

        root.addView(top, new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, dp(70)));

        // ---------- 控制区：左半区（前进/后退） + 右半区（左转/右转） ----------
        LinearLayout mid = new LinearLayout(this);
        mid.setOrientation(LinearLayout.HORIZONTAL);
        LinearLayout.LayoutParams midLp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f);
        midLp.topMargin = dp(12);

        // 左半区：上下分
        LinearLayout leftCol = new LinearLayout(this);
        leftCol.setOrientation(LinearLayout.VERTICAL);

        Button btnF = actionButton("↑\n前进", Color.parseColor("#2E7D32"), "F");
        Button btnB = actionButton("↓\n后退", Color.parseColor("#37474F"), "B");
        LinearLayout.LayoutParams half = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f);
        half.bottomMargin = dp(8);
        leftCol.addView(btnF, half);

        LinearLayout.LayoutParams half2 = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, 0, 1f);
        half2.topMargin = dp(8);
        leftCol.addView(btnB, half2);

        // 右半区：左右分
        LinearLayout rightRow = new LinearLayout(this);
        rightRow.setOrientation(LinearLayout.HORIZONTAL);

        Button btnL = actionButton("←\n左转", Color.parseColor("#6A1B9A"), "L");
        Button btnR = actionButton("→\n右转", Color.parseColor("#6A1B9A"), "R");
        LinearLayout.LayoutParams lLp = new LinearLayout.LayoutParams(0,
                LinearLayout.LayoutParams.MATCH_PARENT, 1f);
        lLp.rightMargin = dp(8);
        rightRow.addView(btnL, lLp);
        LinearLayout.LayoutParams rLp = new LinearLayout.LayoutParams(0,
                LinearLayout.LayoutParams.MATCH_PARENT, 1f);
        rLp.leftMargin = dp(8);
        rightRow.addView(btnR, rLp);

        LinearLayout.LayoutParams leftLp = new LinearLayout.LayoutParams(0,
                LinearLayout.LayoutParams.MATCH_PARENT, 1f);
        leftLp.rightMargin = dp(8);
        mid.addView(leftCol, leftLp);
        LinearLayout.LayoutParams rightLp = new LinearLayout.LayoutParams(0,
                LinearLayout.LayoutParams.MATCH_PARENT, 1f);
        rightLp.leftMargin = dp(8);
        mid.addView(rightRow, rightLp);

        root.addView(mid, midLp);

        // ---------- 日志 ----------
        tvLog = new TextView(this);
        tvLog.setTextSize(12);
        tvLog.setTextColor(Color.parseColor("#78909C"));
        tvLog.setText("指令日志：");
        tvLog.setSingleLine(true);
        LinearLayout.LayoutParams logLp = new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT);
        logLp.topMargin = dp(10);
        root.addView(tvLog, logLp);

        return root;
    }

    private int dp(int v) {
        return (int) (v * getResources().getDisplayMetrics().density);
    }

    private Button flatButton(String text, int color, int sp) {
        Button b = new Button(this);
        b.setText(text);
        b.setTextSize(sp);
        b.setTextColor(Color.WHITE);
        b.setBackgroundColor(color);
        b.setAllCaps(false);
        return b;
    }

    /** 方向键：按下开始动作，松手立刻发 S 停止 */
    private Button actionButton(String text, int color, final String cmd) {
        Button b = flatButton(text, color, 30);
        b.setLayoutParams(new LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.MATCH_PARENT));
        b.setOnTouchListener(new View.OnTouchListener() {
            @Override
            public boolean onTouch(View v, MotionEvent e) {
                if (e.getAction() == MotionEvent.ACTION_DOWN) {
                    send(cmd);
                    v.setPressed(true);
                    v.setBackgroundColor(lighten(cmd));
                } else if (e.getAction() == MotionEvent.ACTION_UP
                        || e.getAction() == MotionEvent.ACTION_CANCEL) {
                    send("S");
                    v.setPressed(false);
                    v.setBackgroundColor(baseColor(cmd));
                }
                return true;
            }
        });
        return b;
    }

    private int baseColor(String cmd) {
        if ("F".equals(cmd)) return Color.parseColor("#2E7D32");
        if ("B".equals(cmd)) return Color.parseColor("#37474F");
        return Color.parseColor("#6A1B9A");
    }

    private int lighten(String cmd) {
        if ("F".equals(cmd)) return Color.parseColor("#4CAF50");
        if ("B".equals(cmd)) return Color.parseColor("#546E7A");
        return Color.parseColor("#8E24AA");
    }

    // ================= 权限 =================
    private void requestBtPermissions() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            requestPermissions(new String[]{
                    Manifest.permission.BLUETOOTH_CONNECT,
                    Manifest.permission.BLUETOOTH_SCAN
            }, 1);
        }
    }

    // ================= 连接 =================
    private void chooseDevice() {
        if (adapter == null) {
            setState("本机不支持蓝牙");
            return;
        }
        if (!adapter.isEnabled()) {
            setState("请先打开手机蓝牙");
            return;
        }
        Set<BluetoothDevice> paired = adapter.getBondedDevices();
        if (paired == null || paired.isEmpty()) {
            setState("没有已配对设备，请先在系统设置里配对 HC-05");
            return;
        }

        final ArrayList<BluetoothDevice> list = new ArrayList<BluetoothDevice>(paired);
        String[] names = new String[list.size()];
        for (int i = 0; i < list.size(); i++) {
            names[i] = list.get(i).getName() + "\n" + list.get(i).getAddress();
        }
        new AlertDialog.Builder(this)
                .setTitle("选择蓝牙设备")
                .setItems(names, new DialogInterface.OnClickListener() {
                    @Override
                    public void onClick(DialogInterface d, int which) {
                        connect(list.get(which));
                    }
                })
                .setNegativeButton("取消", null)
                .show();
    }

    private void connect(final BluetoothDevice device) {
        setState("连接中…" + device.getName());
        new Thread(new Runnable() {
            @Override
            public void run() {
                try {
                    if (adapter.isDiscovering()) {
                        adapter.cancelDiscovery();
                    }
                    closeQuietly();
                    socket = device.createRfcommSocketToServiceRecord(SPP_UUID);
                    socket.connect();
                    out = socket.getOutputStream();
                    connected = true;
                    setState("已连接 " + device.getName());
                } catch (IOException e) {
                    connected = false;
                    setState("连接失败：" + e.getMessage());
                    closeQuietly();
                }
            }
        }).start();
    }

    // ================= 指令 =================
    private void send(final String cmd) {
        log(cmd);
        if (!connected || out == null) {
            setState("未连接，指令未发送");
            return;
        }
        new Thread(new Runnable() {
            @Override
            public void run() {
                try {
                    out.write(cmd.getBytes());
                    out.flush();
                } catch (IOException e) {
                    connected = false;
                    setState("发送失败，已断开");
                }
            }
        }).start();
    }

    private void log(String cmd) {
        String name;
        if ("F".equals(cmd)) name = "前进";
        else if ("B".equals(cmd)) name = "后退";
        else if ("L".equals(cmd)) name = "左转";
        else if ("R".equals(cmd)) name = "右转";
        else name = "停止";

        logBuf.append(cmd).append(" ").append(name).append(" → ");
        if (logBuf.length() > 160) {
            logBuf.delete(0, logBuf.length() - 160);
        }
        ui.post(new Runnable() {
            @Override
            public void run() {
                tvLog.setText("指令日志：" + logBuf);
            }
        });
    }

    private void setState(final String s) {
        ui.post(new Runnable() {
            @Override
            public void run() {
                tvState.setText(s);
            }
        });
    }

    private void closeQuietly() {
        connected = false;
        try {
            if (out != null) out.close();
        } catch (IOException ignored) {
        }
        try {
            if (socket != null) socket.close();
        } catch (IOException ignored) {
        }
        out = null;
        socket = null;
    }

    @Override
    protected void onDestroy() {
        closeQuietly();
        super.onDestroy();
    }
}
