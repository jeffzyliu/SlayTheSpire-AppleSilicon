import com.badlogic.gdx.ApplicationAdapter;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.backends.lwjgl.LwjglApplication;
import com.badlogic.gdx.backends.lwjgl.LwjglApplicationConfiguration;
import com.badlogic.gdx.controllers.Controller;
import com.badlogic.gdx.controllers.ControllerAdapter;
import com.badlogic.gdx.controllers.Controllers;
import com.badlogic.gdx.graphics.GL20;
import java.util.HashMap;
import java.util.Map;
import org.lwjgl.opengl.Display;

/** Asks for one movement after the other on a real controller, and says how the libraries of the game report it. */
public final class ControllerCheck extends ApplicationAdapter {
    /** What to do, and the code that the game expects by default: a button, or 1000 + axis (-1000 - axis for the negative half). */
    private static final Object[][] STEPS = {
        {"press A (on a PlayStation controller: cross)", 0}, {"press B (circle)", 1}, {"press X (square)", 2}, {"press Y (triangle)", 3},
        {"push the left stick up", -1000}, {"push the left stick down", 1000},
        {"push the left stick to the left", -1001}, {"push the left stick to the right", 1001},
    };

    private boolean started;
    private int step;
    private int asDefault;
    private final Map<Integer, Integer> held = new HashMap<Integer, Integer>();

    public static void main(String[] args) {
        LwjglApplicationConfiguration c = new LwjglApplicationConfiguration();
        c.title = "Controller check: read the terminal, keep this window in front";
        c.width = 640;
        c.height = 200;
        c.foregroundFPS = c.backgroundFPS = 60;
        new LwjglApplication(new ControllerCheck(), c);
        System.out.println("Click on the new window, so that it has the focus. Close it to stop.");
    }

    @Override public void render() {
        Gdx.gl.glClearColor(0.1f, 0.3f, 0.2f, 1);
        Gdx.gl.glClear(GL20.GL_COLOR_BUFFER_BIT);
        if (started || !Display.isActive()) return; // the library aborts the program if no window has the focus
        started = true;
        if (Controllers.getControllers().size == 0) {
            end("No controller found. Connect it before you start this check. The game would not see it either.", 1);
            return;
        }
        for (Controller c : Controllers.getControllers()) System.out.println("Found: " + c.getName());
        System.out.println("The game uses the first one.");
        Controllers.getControllers().first().addListener(new ControllerAdapter() {
            @Override public boolean buttonDown(Controller c, int button) {
                got(button);
                return false;
            }
            @Override public boolean axisMoved(Controller c, int axis, float value) {
                int now = value > 0.5f ? 1 : value < -0.5f ? -1 : 0;
                // a trigger rests at one end: its first report is not a movement
                Integer before = held.put(axis, now);
                if (now != 0 && before != null && before == 0) got(now * (1000 + axis));
                return false;
            }
        });
        ask();
    }

    private void ask() {
        System.out.println((step + 1) + "/" + STEPS.length + "  Please " + STEPS[step][0] + ", and let go.");
    }

    private void got(int code) {
        if (step >= STEPS.length) return;
        boolean same = code == (Integer) STEPS[step][1];
        if (same) asDefault++;
        String name = Math.abs(code) < 1000 ? "button " + code : "axis " + (Math.abs(code) - 1000) + (code > 0 ? " +" : " -");
        System.out.println("     " + name + (same ? ", as the game expects" : ", not what the game expects by default"));
        if (++step < STEPS.length) ask();
        else end(asDefault + " of " + STEPS.length + " are as the game expects. The others can be changed in the game: Settings, Input Settings.", 0);
    }

    private static void end(String message, int status) {
        System.out.println(message);
        System.out.flush();
        Runtime.getRuntime().halt(status);
    }
}
