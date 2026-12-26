import com.evacipated.cardcrawl.modthespire.lib.SpirePatch;
import com.megacrit.cardcrawl.desktop.DesktopLauncher;

/** Starts the harness in a game that ModTheSpire loads: a patch that runs at the end of DesktopLauncher.main. */
@SpirePatch(clz = DesktopLauncher.class, method = "main")
public final class HarnessMod {
    public static void Postfix(String[] args) throws Exception {
        Harness.attach();
    }
}
