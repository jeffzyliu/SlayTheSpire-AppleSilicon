import com.sun.jna.NativeLibrary;

/** Moves the focus and the pointer of stand_in_desktop.m, if that is loaded. */
final class StandInDesktop {
    private static final String PATH = System.getProperty("standInDesktop");

    private StandInDesktop() {}

    static boolean isLoaded() { return PATH != null; }

    static void otherApp(boolean active) { call("other_app", active ? 1 : 0); }
    static void palette(boolean open) { call("palette", open ? 1 : 0); }
    static void showArrow() { call("show_arrow"); }
    static void moveMouse(double x, double y) { call("move_mouse", x, y); }
    static void click() { call("click"); }
    static void rightClick() { call("right_click"); }
    static void scroll(int lines) { call("scroll", lines); }
    static void shift(boolean down) { call("shift", down ? 1 : 0); }
    static void resizeOften(int milliseconds) { call("resize_often", milliseconds); }
    static void mouseOften(int milliseconds) { call("mouse_often", milliseconds); }
    static void type(String text, int keyCode) { call("type", text, keyCode); }
    static void mainDisplay(double width, double height) { call("main_display", width, height); }
    static void cover(boolean covered) { call("cover", covered ? 1 : 0); }
    static void arrange(int how) { call("arrange", how); }
    static boolean inMissionControl() { return (call("in_mission_control") & 0xFF) != 0; }
    static int viewsAlive() { return call("views_alive"); }
    static int windowLevel() { return call("window_level"); }
    static boolean pointerVisible() { return (call("pointer_visible") & 0xFF) != 0; }

    private static int call(String function, Object... arguments) {
        return NativeLibrary.getInstance(PATH).getFunction("stand_in_" + function).invokeInt(arguments);
    }
}
