import com.badlogic.gdx.Application;
import com.badlogic.gdx.Gdx;
import com.badlogic.gdx.Graphics;
import com.badlogic.gdx.Input;
import com.badlogic.gdx.controllers.Controller;
import com.badlogic.gdx.controllers.ControllerAdapter;
import com.badlogic.gdx.controllers.Controllers;
import com.badlogic.gdx.files.FileHandle;
import com.badlogic.gdx.graphics.Pixmap;
import com.badlogic.gdx.graphics.PixmapIO;
import com.badlogic.gdx.math.MathUtils;
import com.badlogic.gdx.math.RandomXS128;
import com.badlogic.gdx.utils.ScreenUtils;
import com.megacrit.cardcrawl.actions.GameActionManager;
import com.megacrit.cardcrawl.cards.AbstractCard;
import com.megacrit.cardcrawl.cards.CardGroup;
import com.megacrit.cardcrawl.cards.CardQueueItem;
import com.megacrit.cardcrawl.characters.AbstractPlayer;
import com.megacrit.cardcrawl.core.AbstractCreature;
import com.megacrit.cardcrawl.core.CardCrawlGame;
import com.megacrit.cardcrawl.core.Settings;
import com.megacrit.cardcrawl.desktop.DesktopLauncher;
import com.megacrit.cardcrawl.dungeons.AbstractDungeon;
import com.megacrit.cardcrawl.helpers.ModHelper;
import com.megacrit.cardcrawl.helpers.SeedHelper;
import com.megacrit.cardcrawl.helpers.controller.CInputHelper;
import com.megacrit.cardcrawl.map.MapRoomNode;
import com.megacrit.cardcrawl.monsters.AbstractMonster;
import com.megacrit.cardcrawl.potions.AbstractPotion;
import com.megacrit.cardcrawl.potions.PotionSlot;
import com.megacrit.cardcrawl.powers.AbstractPower;
import com.megacrit.cardcrawl.relics.AbstractRelic;
import com.megacrit.cardcrawl.rewards.RewardItem;
import com.megacrit.cardcrawl.rooms.AbstractRoom;
import com.megacrit.cardcrawl.screens.CardRewardScreen;
import com.megacrit.cardcrawl.screens.mainMenu.MenuButton;
import com.megacrit.cardcrawl.screens.options.ConfirmPopup;
import java.io.BufferedReader;
import java.io.File;
import java.io.FileWriter;
import java.io.InputStreamReader;
import java.io.PrintWriter;
import java.lang.management.ManagementFactory;
import java.lang.reflect.Field;
import java.lang.reflect.InvocationHandler;
import java.lang.reflect.InvocationTargetException;
import java.lang.reflect.Method;
import java.lang.reflect.Proxy;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.lwjgl.opengl.Display;

/**
 * Plays a fixed script in the unmodified game and writes what happened, for comparison between builds.
 *
 * System properties: harness.out (output folder), harness.seed (as shown in the game), harness.floors (fights to win),
 * harness.character (default IRONCLAD), harness.continue (true: save and quit in the second turn of the second fight, then continue),
 * harness.controllers (true: load the controller library, with the help of tests/controller/controller.m),
 * harness.fakeController (file for the events of the made-up controller in it: also play a turn with that controller),
 * harness.rusage (path of the rusage tool; its presence selects the benchmark mode).
 * Output: trace.jsonl (one game state per decision), *.png, images.txt (mapped libraries), result.txt.
 * The benchmark mode skips screenshots, and adds frames.csv (nanoseconds, in combat or not) and
 * usage-start.txt and usage-end.txt (process counters at the start and the end of the run).
 */
public final class Harness implements Runnable {
    private static final float DELTA = 1.0f / 60.0f;
    private static final int SETTLE_FRAMES = 10;
    private static final int STUCK_FRAMES = 60 * 120;
    private static final long WALL_LIMIT_MS = 5 * 60 * 1000;

    private final File out = new File(System.getProperty("harness.out"));
    private final String seed = System.getProperty("harness.seed", "ARM64");
    private final int floors = Integer.getInteger("harness.floors", 3);
    private final String rusage = System.getProperty("harness.rusage");
    private final PrintWriter trace;

    private boolean prepared;
    private boolean menuSeen;
    private boolean runStarted;
    private boolean combatShot;
    private boolean finished;
    private long[] frameNanos = new long[1 << 16];
    private int frameCount;
    private long previousFrame;
    private long frame;
    private long lastAction;
    private int settled;
    private int combatsWon;
    private int leavingFloor = -1;
    private final boolean testControllers = Boolean.getBoolean("harness.controllers");
    private final String fakeController = System.getProperty("harness.fakeController");
    /** What the fake controller still has to do: an event (or null), then the number of frames to wait. */
    private final ArrayDeque<Object[]> controllerSteps = new ArrayDeque<Object[]>();
    private int controllerWait;
    private boolean controllersLoaded;
    private int controllerTurns;
    private boolean continueLater = Boolean.getBoolean("harness.continue");
    private boolean quit;
    private int cursorX;
    private int cursorY;
    private String controllers = "not tested";

    private Harness() throws Exception {
        trace = new PrintWriter(new File(out, "trace.jsonl"), "UTF-8");
    }

    public static void main(String[] args) throws Exception {
        DesktopLauncher.main(args);
        attach();
    }

    static void attach() throws Exception {
        Harness harness = new Harness();
        startWatchdog(harness);
        // LwjglApplication sets Gdx.app in its constructor and runs posted work after create(), before the first frame.
        Gdx.app.postRunnable(harness);
    }

    private static void startWatchdog(final Harness harness) {
        Thread t = new Thread("harness-watchdog") {
            @Override public void run() {
                try {
                    Thread.sleep(WALL_LIMIT_MS);
                } catch (InterruptedException e) {
                    return;
                }
                for (Map.Entry<Thread, StackTraceElement[]> e : Thread.getAllStackTraces().entrySet()) {
                    System.err.println(e.getKey());
                    for (StackTraceElement s : e.getValue()) System.err.println("    at " + s);
                }
                harness.writeResult("FAIL wall clock limit");
                Runtime.getRuntime().halt(3);
            }
        };
        t.setDaemon(true);
        t.start();
    }

    @Override public void run() {
        if (finished) return;
        try {
            if (!prepared) {
                prepare();
                prepared = true;
            }
            frame++;
            if (rusage != null && runStarted) timeFrame();
            step();
            if (!finished && frame - lastAction > STUCK_FRAMES) fail("no progress; " + where());
        } catch (Throwable t) {
            t.printStackTrace();
            fail(t.toString());
        }
        if (!finished) Gdx.app.postRunnable(this);
    }

    // --- determinism -------------------------------------------------------------------------

    /** Fixed frame time, no user input, and seeded global generators: the game uses all three for game logic. */
    private void prepare() throws Exception {
        final Graphics graphics = Gdx.graphics;
        Gdx.graphics = proxy(Graphics.class, new InvocationHandler() {
            @Override public Object invoke(Object p, Method m, Object[] a) throws Throwable {
                String n = m.getName();
                if (n.equals("getDeltaTime") || n.equals("getRawDeltaTime")) return DELTA;
                if (n.equals("getFramesPerSecond")) return 60;
                return call(graphics, m, a);
            }
        });
        final Input input = Gdx.input;
        Gdx.input = proxy(Input.class, new InvocationHandler() {
            @Override public Object invoke(Object p, Method m, Object[] a) throws Throwable {
                Class<?> r = m.getReturnType();
                String n = m.getName();
                if (n.equals("setCursorPosition")) {
                    cursorX = (Integer) a[0];
                    cursorY = (Integer) a[1];
                    return null;
                }
                // with a controller, the game moves the cursor and then looks what is under it
                if (fakeController != null && n.equals("getX")) return cursorX;
                if (fakeController != null && n.equals("getY")) return cursorY;
                if (n.startsWith("get") && r == int.class) return 0;
                if (n.startsWith("is") && r == boolean.class) return false;
                if (n.equals("justTouched")) return false;
                return call(input, m, a);
            }
        });
        // The game looks for controllers at whatever moment its window first has focus, and a connected one would
        // change the input mode. Keep it from doing so; loadControllers does it at a fixed point.
        field(CInputHelper.class, "initializedController").setBoolean(null, true);
        seedGlobals();
    }

    private static void seedGlobals() throws Exception {
        MathUtils.random = new RandomXS128(1);
        // Collections.shuffle(list) without a generator uses this lazily created one
        Field r = java.util.Collections.class.getDeclaredField("r");
        r.setAccessible(true);
        r.set(null, new java.util.Random(1));
    }

    private static <T> T proxy(Class<T> type, InvocationHandler h) {
        return type.cast(Proxy.newProxyInstance(Harness.class.getClassLoader(), new Class<?>[] {type}, h));
    }

    private static Object call(Object target, Method m, Object[] a) throws Throwable {
        try {
            return m.invoke(target, a);
        } catch (InvocationTargetException e) {
            throw e.getCause();
        }
    }

    // --- script ------------------------------------------------------------------------------

    private void step() throws Exception {
        if (CardCrawlGame.mode == CardCrawlGame.GameMode.SPLASH) return;
        if (!controllerSteps.isEmpty()) {
            stepController();
            return;
        }
        if (!menuSeen) {
            if (!settle(CardCrawlGame.mode == CardCrawlGame.GameMode.CHAR_SELECT && CardCrawlGame.mainMenuScreen != null, 120)) return;
            menuSeen = true;
            record("menu", "\"version\":" + quote(CardCrawlGame.TRUE_VERSION_NUM) + ",\"steam\":" + CardCrawlGame.publisherIntegration.isInitialized());
            screenshot("menu");
            return;
        }
        if (!runStarted) {
            if (testControllers && !loadControllers()) return;
            startRun();
            if (rusage != null) writeUsage("start");
            runStarted = true;
            return;
        }
        if (quit) {
            if (settle(CardCrawlGame.mode == CardCrawlGame.GameMode.CHAR_SELECT && CardCrawlGame.mainMenuScreen != null && !CardCrawlGame.mainMenuScreen.fadedOut, 120)) continueRun();
            return;
        }
        if (CardCrawlGame.mode != CardCrawlGame.GameMode.GAMEPLAY || CardCrawlGame.dungeonTransitionScreen != null
                || CardCrawlGame.dungeon == null || AbstractDungeon.currMapNode == null) return;

        AbstractRoom room = AbstractDungeon.getCurrRoom();
        if (AbstractDungeon.screen == AbstractDungeon.CurrentScreen.DEATH) {
            state("death");
            finish("PASS died on floor " + AbstractDungeon.floorNum);
        } else if (AbstractDungeon.screen == AbstractDungeon.CurrentScreen.MAP) {
            if (settle(room.phase == AbstractRoom.RoomPhase.COMPLETE && !AbstractDungeon.isFadingOut && !AbstractDungeon.isFadingIn
                    && leavingFloor != AbstractDungeon.floorNum, SETTLE_FRAMES)) onMap();
        } else if (AbstractDungeon.screen == AbstractDungeon.CurrentScreen.CARD_REWARD) {
            if (settle(true, SETTLE_FRAMES)) pickCard();
        } else if (AbstractDungeon.screen == AbstractDungeon.CurrentScreen.COMBAT_REWARD) {
            if (settle(AbstractDungeon.effectsQueue.isEmpty(), SETTLE_FRAMES)) claimRewards();
        } else if (room.phase == AbstractRoom.RoomPhase.COMBAT) {
            if (settle(playerCanAct(room), SETTLE_FRAMES)) onTurn();
        } else {
            settled = 0;
        }
    }

    private boolean settle(boolean condition, int frames) {
        settled = condition ? settled + 1 : 0;
        if (settled < frames) return false;
        settled = 0;
        lastAction = frame;
        return true;
    }

    /** True when done. */
    private boolean loadControllers() throws Exception {
        if (!controllersLoaded) {
            controllersLoaded = true;
            if (!Display.isActive()) throw new IllegalStateException("no focus; the controller library would abort the program");
            controllers = Controllers.getControllers().size + " found";
            if (fakeController == null) return true;
            testFakeController();
            return false;
        }
        field(CInputHelper.class, "initializedController").setBoolean(null, false);
        CInputHelper.initializeIfAble();
        record("controller", "\"model\":" + quote(String.valueOf(CInputHelper.model)));
        return true;
    }

    /** Moves everything on the fake controller, and records what arrives in Java. The game does not listen yet. */
    private void testFakeController() {
        Controller c = Controllers.getControllers().first();
        record("controller", "\"name\":" + quote(c.getName()));
        c.addListener(new ControllerAdapter() {
            @Override public boolean buttonDown(Controller c, int button) {
                record("controller", "\"down\":" + button);
                return false;
            }
            @Override public boolean buttonUp(Controller c, int button) {
                record("controller", "\"up\":" + button);
                return false;
            }
            @Override public boolean axisMoved(Controller c, int axis, float value) {
                record("controller", "\"axis\":" + axis + ",\"value\":" + value);
                return false;
            }
        });
        for (int i = 0; i < 12; i++) press(i, 2);
        int[][] positions = {{0, 1, 127, 255, 128}, {0, 1, 32767, 65535, 32768}, {-32768, -1, 1, 32767, 0}, {-127, -1, 1, 127, 0}};
        for (int i = 0; i < positions.length; i++) for (int p : positions[i]) controllerStep("a " + i + " " + p, 2);
    }

    /** The first turn of the game with the controller: a card with the stick and A, then the end of the turn with Y. */
    private void playTurnWithController() {
        controllerStep("a 1 65535", 10);
        controllerStep("a 1 32768", 20);
        press(0, 30); // choose the card; the stick is then on the target
        press(0, 90);
    }

    private void press(int button, int frames) {
        controllerStep("b " + button + " 1", 2);
        controllerStep("b " + button + " 0", frames);
    }

    private void controllerStep(String event, int frames) {
        controllerSteps.add(new Object[] {event, frames});
    }

    private void stepController() throws Exception {
        lastAction = frame;
        if (controllerWait > 0) {
            if (--controllerWait == 0) controllerSteps.remove();
            return;
        }
        Object[] step = controllerSteps.peek();
        controllerWait = (Integer) step[1];
        try (FileWriter w = new FileWriter(fakeController, true)) {
            w.write(step[0] + "\n");
        }
    }

    /** What CharacterSelectScreen does when the player confirms, with a chosen seed. */
    private void startRun() throws Exception {
        seedGlobals();
        CardCrawlGame.chosenCharacter = AbstractPlayer.PlayerClass.valueOf(System.getProperty("harness.character", "IRONCLAD"));
        Settings.seed = SeedHelper.getLong(seed);
        Settings.seedSet = true;
        Settings.isDailyRun = false;
        ModHelper.setModsFalse();
        AbstractDungeon.generateSeeds();
        AbstractDungeon.isAscensionMode = false;
        AbstractDungeon.ascensionLevel = 0;
        CardCrawlGame.mainMenuScreen.isFadingOut = true;
        CardCrawlGame.mainMenuScreen.fadeOutMusic();
        record("start", "\"seed\":" + quote(seed));
    }

    /** What the buttons "Save & Quit" and "Continue" do. The game saved when the fight began, so the fight starts again. */
    private void saveAndQuit() throws Exception {
        record("quit", "\"turn\":" + GameActionManager.turn);
        Method yes = ConfirmPopup.class.getDeclaredMethod("yesButtonEffect");
        yes.setAccessible(true);
        yes.invoke(new ConfirmPopup("", "", ConfirmPopup.ConfirmType.EXIT));
        quit = true;
    }

    private void continueRun() throws Exception {
        for (MenuButton b : CardCrawlGame.mainMenuScreen.buttons) {
            if (b.result != MenuButton.ClickResult.RESUME_GAME) continue;
            seedGlobals();
            record("continue", "\"seed\":" + quote(seed));
            b.buttonEffect();
            quit = false;
            return;
        }
        fail("the menu does not offer to continue");
    }

    private void onMap() throws Exception {
        if (AbstractDungeon.floorNum == 0) recordMap();
        state("map");
        screenshot("map-" + AbstractDungeon.floorNum);
        if (combatsWon >= floors) {
            finish("PASS " + combatsWon + " combats won");
            return;
        }
        MapRoomNode next = null;
        for (ArrayList<MapRoomNode> row : AbstractDungeon.map) {
            for (MapRoomNode n : row) {
                boolean open = AbstractDungeon.firstRoomChosen ? AbstractDungeon.getCurrMapNode().isConnectedTo(n) : n.y == 0 && n.hasEdges();
                if (open && next == null && hasFightPath(n, floors - combatsWon)) next = n;
            }
        }
        if (next == null) {
            fail("no path of " + (floors - combatsWon) + " fights from floor " + AbstractDungeon.floorNum + "; choose another seed");
            return;
        }
        record("go", "\"x\":" + next.x + ",\"y\":" + next.y);
        // the same end state as a click on the node; MapRoomNode.update does the rest when its timer runs out
        leavingFloor = AbstractDungeon.floorNum;
        AbstractDungeon.dungeonMapScreen.dismissable = true;
        AbstractDungeon.firstRoomChosen = true;
        field(MapRoomNode.class, "animWaitTimer").setFloat(next, 0.25f);
    }

    private static boolean hasFightPath(MapRoomNode from, int fights) {
        if (fights == 0) return true;
        if (from.room == null || !"M".equals(from.room.getMapSymbol())) return false;
        if (fights == 1) return true;
        for (ArrayList<MapRoomNode> row : AbstractDungeon.map) {
            for (MapRoomNode n : row) if (from.isConnectedTo(n) && hasFightPath(n, fights - 1)) return true;
        }
        return false;
    }

    private static boolean playerCanAct(AbstractRoom room) {
        GameActionManager a = AbstractDungeon.actionManager;
        for (AbstractMonster m : room.monsters.monsters) {
            if (!m.isDeadOrEscaped() && m.intent == AbstractMonster.Intent.DEBUG) return false; // not shown yet
        }
        return !room.isBattleOver && AbstractRoom.waitTimer <= 0.0f && !AbstractDungeon.isScreenUp
                && a.phase == GameActionManager.Phase.WAITING_ON_USER && a.currentAction == null && a.actions.isEmpty()
                && a.preTurnActions.isEmpty() && a.cardQueue.isEmpty() && a.monsterQueue.isEmpty() && !a.turnHasEnded
                && !AbstractDungeon.player.endTurnQueued && !AbstractDungeon.player.isEndingTurn
                && AbstractDungeon.overlayMenu.endTurnButton.enabled && !room.monsters.areMonstersBasicallyDead();
    }

    private void onTurn() throws Exception {
        state("turn");
        if (fakeController != null && controllerTurns < 3) {
            controllerTurns++;
            int played = AbstractDungeon.actionManager.cardsPlayedThisTurn.size();
            if (controllerTurns == 1) {
                playTurnWithController();
                return;
            }
            if (controllerTurns == 2) {
                screenshot("controller");
                if (played != 1) fail("the controller played " + played + " cards, not 1");
                press(3, 10);
                return;
            }
            if (GameActionManager.turn != 2) fail("the controller did not end the turn");
            else controllers += ", played a turn";
        }
        if (finished) return;
        if (continueLater && combatsWon == 1 && GameActionManager.turn == 2) {
            continueLater = false;
            saveAndQuit();
            return;
        }
        if (!combatShot) {
            combatShot = true;
            screenshot("combat");
        }
        AbstractMonster target = null;
        for (AbstractMonster m : AbstractDungeon.getMonsters().monsters) {
            if (!m.isDeadOrEscaped()) {
                target = m;
                break;
            }
        }
        for (AbstractCard c : AbstractDungeon.player.hand.group) {
            if (c.canUse(AbstractDungeon.player, target)) {
                record("play", "\"card\":" + quote(c.cardID));
                AbstractDungeon.actionManager.cardQueue.add(new CardQueueItem(c, target));
                return;
            }
        }
        record("end", "\"turn\":" + GameActionManager.turn);
        AbstractDungeon.overlayMenu.endTurnButton.disable(true);
    }

    private void claimRewards() {
        List<RewardItem> rewards = AbstractDungeon.combatRewardScreen.rewards;
        for (int i = 0; i < rewards.size(); i++) {
            RewardItem r = rewards.get(i);
            if (r.type == RewardItem.RewardType.POTION && !hasPotionSlot()) continue;
            record("claim", "\"reward\":" + quote(r.type.name()));
            r.isDone = true;
            return;
        }
        combatsWon++;
        AbstractDungeon.closeCurrentScreen();
        AbstractDungeon.dungeonMapScreen.open(false);
    }

    private static boolean hasPotionSlot() {
        for (AbstractPotion p : AbstractDungeon.player.potions) if (p instanceof PotionSlot) return true;
        return false;
    }

    private void pickCard() throws Exception {
        CardRewardScreen s = AbstractDungeon.cardRewardScreen;
        AbstractCard c = s.rewardGroup.get(0);
        for (AbstractCard o : s.rewardGroup) {
            if (o.type == AbstractCard.CardType.ATTACK) {
                c = o;
                break;
            }
        }
        record("pick", "\"card\":" + quote(c.cardID) + ",\"from\":" + cards(s.rewardGroup));
        // the private steps cardSelectUpdate takes when a card is clicked
        Method acquire = CardRewardScreen.class.getDeclaredMethod("acquireCard", AbstractCard.class);
        acquire.setAccessible(true);
        acquire.invoke(s, c);
        Method take = CardRewardScreen.class.getDeclaredMethod("takeReward");
        take.setAccessible(true);
        take.invoke(s);
        AbstractDungeon.closeCurrentScreen();
    }

    // --- output ------------------------------------------------------------------------------

    private void record(String event, String fields) {
        trace.println("{\"frame\":" + frame + ",\"event\":" + quote(event) + "," + fields + "}");
        trace.flush();
    }

    private void state(String event) {
        AbstractPlayer p = AbstractDungeon.player;
        StringBuilder b = new StringBuilder();
        b.append("\"floor\":").append(AbstractDungeon.floorNum).append(",\"hp\":").append(p.currentHealth)
                .append(",\"maxHp\":").append(p.maxHealth).append(",\"gold\":").append(p.gold).append(",\"block\":").append(p.currentBlock);
        b.append(",\"deck\":").append(cards(p.masterDeck.group));
        b.append(",\"relics\":[");
        for (AbstractRelic r : p.relics) b.append(quote(r.relicId)).append(':').append(r.counter).append(' ');
        b.append("],\"potions\":[");
        for (AbstractPotion o : p.potions) b.append(quote(o.ID)).append(' ');
        b.append(']');
        AbstractRoom room = AbstractDungeon.getCurrRoom();
        if (room != null && room.phase == AbstractRoom.RoomPhase.COMBAT) {
            b.append(",\"turn\":").append(GameActionManager.turn).append(",\"energy\":").append(com.megacrit.cardcrawl.ui.panels.EnergyPanel.totalCount);
            pile(b, "hand", p.hand);
            pile(b, "draw", p.drawPile);
            pile(b, "discard", p.discardPile);
            pile(b, "exhaust", p.exhaustPile);
            powers(b, p);
            b.append(",\"monsters\":[");
            for (AbstractMonster m : room.monsters.monsters) {
                b.append('{').append("\"id\":").append(quote(m.id)).append(",\"hp\":").append(m.currentHealth).append(",\"block\":").append(m.currentBlock)
                        .append(",\"move\":").append(m.nextMove).append(",\"intent\":").append(quote(m.intent.name()))
                        .append(",\"damage\":").append(m.getIntentDmg());
                powers(b, m);
                b.append("} ");
            }
            b.append(']');
        }
        b.append(",\"rng\":[").append(AbstractDungeon.monsterRng.counter).append(',').append(AbstractDungeon.eventRng.counter).append(',')
                .append(AbstractDungeon.cardRng.counter).append(',').append(AbstractDungeon.treasureRng.counter).append(',')
                .append(AbstractDungeon.relicRng.counter).append(',').append(AbstractDungeon.potionRng.counter).append(',')
                .append(AbstractDungeon.monsterHpRng.counter).append(',').append(AbstractDungeon.aiRng.counter).append(',')
                .append(AbstractDungeon.shuffleRng.counter).append(',').append(AbstractDungeon.cardRandomRng.counter).append(',')
                .append(AbstractDungeon.miscRng.counter).append(']');
        record(event, b.toString());
    }

    private void recordMap() {
        StringBuilder b = new StringBuilder("\"rooms\":\"");
        for (ArrayList<MapRoomNode> row : AbstractDungeon.map) {
            for (MapRoomNode n : row) b.append(n.room == null ? "." : n.room.getMapSymbol());
            b.append('/');
        }
        record("dungeon", b.append("\",\"boss\":").append(quote(AbstractDungeon.bossKey)).toString());
    }

    private static void pile(StringBuilder b, String name, CardGroup g) {
        b.append(",\"").append(name).append("\":").append(cards(g.group));
    }

    private static void powers(StringBuilder b, AbstractCreature c) {
        b.append(",\"powers\":[");
        for (AbstractPower p : c.powers) b.append(quote(p.ID)).append(':').append(p.amount).append(' ');
        b.append(']');
    }

    private static String cards(List<AbstractCard> cards) {
        StringBuilder b = new StringBuilder("[");
        for (AbstractCard c : cards) {
            if (b.length() > 1) b.append(',');
            b.append(quote(c.cardID + (c.upgraded ? "+" + c.timesUpgraded : "")));
        }
        return b.append(']').toString();
    }

    private static String quote(String s) {
        return s == null ? "null" : '"' + s.replace("\\", "\\\\").replace("\"", "\\\"") + '"';
    }

    /** Time since the last frame; negative outside combat. */
    private void timeFrame() {
        long now = System.nanoTime();
        if (previousFrame != 0 && frameCount < frameNanos.length) {
            boolean combat = AbstractDungeon.currMapNode != null && AbstractDungeon.getCurrRoom() != null
                    && AbstractDungeon.getCurrRoom().phase == AbstractRoom.RoomPhase.COMBAT;
            frameNanos[frameCount++] = combat ? now - previousFrame : previousFrame - now;
        }
        previousFrame = now;
    }

    private void writeFrames() throws Exception {
        try (PrintWriter w = new PrintWriter(new File(out, "frames.csv"), "UTF-8")) {
            for (int i = 0; i < frameCount; i++) w.println(Math.abs(frameNanos[i]) + "," + (frameNanos[i] > 0 ? "combat" : "other"));
        }
    }

    private void writeUsage(String name) throws Exception {
        Process p = new ProcessBuilder(rusage, pid()).redirectErrorStream(true)
                .redirectOutput(new File(out, "usage-" + name + ".txt")).start();
        if (p.waitFor() != 0) throw new IllegalStateException("rusage failed");
    }

    private static String pid() {
        return ManagementFactory.getRuntimeMXBean().getName().split("@")[0];
    }

    /** Renders one more frame, because the back buffer is undefined after the swap. */
    private void screenshot(String name) {
        if (rusage != null) return;
        Gdx.app.getApplicationListener().render();
        frame++;
        int w = Gdx.graphics.getBackBufferWidth();
        int h = Gdx.graphics.getBackBufferHeight();
        Pixmap raw = ScreenUtils.getFrameBufferPixmap(0, 0, w, h);
        Pixmap flipped = new Pixmap(w, h, Pixmap.Format.RGB888);
        for (int y = 0; y < h; y++) flipped.drawPixmap(raw, 0, h - 1 - y, 0, y, w, 1);
        PixmapIO.writePNG(new FileHandle(new File(out, name + ".png")), flipped);
        raw.dispose();
        flipped.dispose();
    }

    private String where() {
        String s = "mode=" + CardCrawlGame.mode + " screen=" + AbstractDungeon.screen;
        if (AbstractDungeon.currMapNode == null) return s;
        GameActionManager a = AbstractDungeon.actionManager;
        return s + " phase=" + AbstractDungeon.getCurrRoom().phase + " floor=" + AbstractDungeon.floorNum
                + " action=" + a.currentAction + " queued=" + a.actions.size() + " ftue=" + AbstractDungeon.ftue;
    }

    private static Field field(Class<?> c, String name) throws Exception {
        Field f = c.getDeclaredField(name);
        f.setAccessible(true);
        return f;
    }

    private void fail(String why) {
        finish("FAIL " + why);
    }

    private void finish(String result) {
        finished = true;
        try {
            if (rusage != null) {
                writeUsage("end");
                writeFrames();
            }
            screenshot("end");
            writeImages();
        } catch (Throwable t) {
            t.printStackTrace();
            result = "FAIL at exit: " + t;
        }
        writeResult(result);
        Application app = Gdx.app;
        app.exit();
    }

    private void writeResult(String result) {
        try (PrintWriter w = new PrintWriter(new File(out, "result.txt"), "UTF-8")) {
            w.println(result);
            w.println("frames " + frame);
            w.println("controllers " + controllers);
            w.println("os.arch " + System.getProperty("os.arch"));
            w.println("java " + System.getProperty("java.vm.name") + " " + System.getProperty("java.version"));
            w.println("gl " + (Gdx.gl == null || !finished ? "?" : Gdx.gl.glGetString(0x1F01) + " / " + Gdx.gl.glGetString(0x1F02)));
        } catch (Exception e) {
            e.printStackTrace();
        }
    }

    /** Every library file mapped into this process, as lsof sees it. */
    private void writeImages() throws Exception {
        Process p = new ProcessBuilder("/usr/sbin/lsof", "-a", "-p", pid(), "-d", "txt", "-Fn").redirectErrorStream(true).start();
        try (BufferedReader r = new BufferedReader(new InputStreamReader(p.getInputStream(), "UTF-8"));
             PrintWriter w = new PrintWriter(new File(out, "images.txt"), "UTF-8")) {
            for (String line; (line = r.readLine()) != null; ) if (line.startsWith("n")) w.println(line.substring(1));
        }
        p.waitFor();
    }
}
