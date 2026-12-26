/** Stands in for the real ModTheSpire: the mod launcher must start it with the Java runtime of the app. */
public class ModTheSpire {
    public static void main(String[] args) {
        System.out.println("started ModTheSpire on " + System.getProperty("os.arch") + " with " + args.length + " arguments");
    }
}
