import com.sun.jna.Callback;
import com.sun.jna.Function;
import com.sun.jna.NativeLibrary;
import com.sun.jna.Pointer;
import org.lwjgl.BufferUtils;
import org.lwjgl.opengl.Display;
import org.lwjgl.opengl.DisplayMode;
import org.lwjgl.opengl.GL11;
import java.nio.ByteBuffer;

/** Changes the window from outside LWJGL, after it was left alone for a while, and prints what a program sees. See ../test-surface.sh. */
public class SurfaceProbe {
    private static final NativeLibrary OBJC = NativeLibrary.getInstance("objc"), SYSTEM = NativeLibrary.getInstance("System");
    private static Callback running; // JNA frees a callback that nothing refers to
    private static double longestFrame;

    public interface Work extends Callback { void invoke(Pointer context); }

    public static void main(String[] args) throws Exception {
        Display.setDisplayMode(new DisplayMode(800, 500));
        Display.setResizable(true);
        Display.create();
        look("window");
        onMainThread(c -> send(window(), "setContentSize:", 1000.0, 600.0));
        look("resized from outside");
        onMainThread(c -> send(window(), "miniaturize:", Pointer.NULL));
        draw(1500);
        onMainThread(c -> send(window(), "deminiaturize:", Pointer.NULL));
        look("minimised and back");
        onMainThread(c -> send(window(), "setContentSize:", 700.0, 400.0));
        look("made smaller from outside");
        Display.setDisplayMode(new DisplayMode(640, 360));
        look("resized by the program");
        System.exit(0);
    }

    private static void look(String name) throws Exception {
        draw(3000);
        int w = Display.getWidth(), h = Display.getHeight();
        GL11.glViewport(0, 0, w, h);
        GL11.glClearColor(0, 1, 0, 1);
        GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
        boolean whole = isDrawn(w - 1, h - 1), tooLarge = isDrawn(w, h - 1) || isDrawn(w - 1, h);
        onMainThread(c -> { try { Thread.sleep(500); } catch (InterruptedException e) { throw new RuntimeException(e); } });
        draw(1000);
        System.out.println(name + " " + w + "x" + h + ", last pixel " + (whole ? "drawn" : "missing") + (tooLarge ? ", surface too large" : "")
            + ", " + (longestFrame > 250 ? "waits" : "does not wait") + " for the main thread");
    }

    private static boolean isDrawn(int x, int y) {
        ByteBuffer pixel = BufferUtils.createByteBuffer(4);
        GL11.glReadPixels(x, y, 1, 1, GL11.GL_RGBA, GL11.GL_UNSIGNED_BYTE, pixel);
        return (pixel.get(1) & 255) == 255;
    }

    private static void draw(int millis) throws Exception {
        longestFrame = 0;
        for (long end = System.currentTimeMillis() + millis; System.currentTimeMillis() < end; Thread.sleep(10)) {
            GL11.glClearColor(0, 0, 0.3f, 1);
            GL11.glClear(GL11.GL_COLOR_BUFFER_BIT);
            long start = System.nanoTime();
            Display.update();
            longestFrame = Math.max(longestFrame, (System.nanoTime() - start) / 1e6);
        }
    }

    private static void onMainThread(Work work) {
        running = work;
        SYSTEM.getFunction("dispatch_async_f").invokeVoid(
            new Object[]{SYSTEM.getGlobalVariableAddress("_dispatch_main_q"), Pointer.NULL, work});
    }

    private static Pointer window() {
        Pointer app = send(OBJC.getFunction("objc_getClass").invokePointer(new Object[]{"NSApplication"}), "sharedApplication");
        Pointer windows = send(app, "windows");
        for (long i = 0; ; i++) {
            Pointer window = send(windows, "objectAtIndex:", i);
            if (OBJC.getFunction("object_getClassName").invokeString(new Object[]{window}, false).equals("MacOSXKeyableWindow")) return window;
        }
    }

    private static Pointer send(Pointer receiver, String selector, Object... arguments) {
        Object[] all = new Object[arguments.length + 2];
        all[0] = receiver;
        all[1] = OBJC.getFunction("sel_registerName").invokePointer(new Object[]{selector});
        System.arraycopy(arguments, 0, all, 2, arguments.length);
        return OBJC.getFunction("objc_msgSend").invokePointer(all);
    }
}
