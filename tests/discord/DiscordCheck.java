import java.io.File;
import net.arikia.dev.drpc.DiscordEventHandlers;
import net.arikia.dev.drpc.DiscordRPC;
import net.arikia.dev.drpc.DiscordRichPresence;
import net.arikia.dev.drpc.DiscordUser;

/** Uses the Discord classes of the game against fake_discord.py, and prints what comes back. */
public final class DiscordCheck {
    private static boolean done;

    public static void main(String[] args) throws Exception {
        DiscordEventHandlers handlers = new DiscordEventHandlers();
        handlers.ready = (DiscordUser u) -> {
            System.out.println("ready: " + u.userId + " " + u.username + " " + u.discriminator + " " + u.avatar);
            DiscordRichPresence p = new DiscordRichPresence();
            p.state = "Act 1 ⚔";
            p.details = "Ironclad";
            p.startTimestamp = 5000000000L;
            p.endTimestamp = 5000000001L;
            p.largeImageKey = "large";
            p.largeImageText = "large text";
            p.smallImageKey = "small";
            p.smallImageText = "small text";
            p.partyId = "party";
            p.partySize = 2;
            p.partyMax = 4;
            p.joinSecret = "join";
            p.spectateSecret = "spectate";
            p.instance = 1;
            DiscordRPC.discordUpdatePresence(p);
        };
        handlers.joinGame = (String secret) -> System.out.println("join: " + secret);
        handlers.spectateGame = (String secret) -> System.out.println("spectate: " + secret);
        handlers.joinRequest = (DiscordUser u) -> {
            System.out.println("request: " + u.userId + " " + u.username);
            DiscordRPC.discordRespond(u.userId, DiscordRPC.DiscordReply.YES);
        };
        handlers.errored = (int code, String message) -> {
            System.out.println("error: " + code + " " + message);
            done = true;
        };
        DiscordRPC.discordInitialize("406644123832156160", handlers, false, null, new File(args[0]));
        for (int i = 0; i < 1000 && !done; i++) {
            DiscordRPC.discordRunCallbacks();
            Thread.sleep(20);
        }
        DiscordRPC.discordShutdown();
        System.out.println(done ? "end" : "no answer");
    }
}
