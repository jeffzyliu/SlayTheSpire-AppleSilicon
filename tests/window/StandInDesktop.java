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
    static void type(String text, int keyCode) { call("type", text, keyCode); }
    static int windowLevel() { return call("window_level"); }
    static boolean pointerVisible() { return (call("pointer_visible") & 0xFF) != 0; }

    private static int call(String function, Object... arguments) {
        return NativeLibrary.getInstance(PATH).getFunction("stand_in_" + function).invokeInt(arguments);
    }
}
