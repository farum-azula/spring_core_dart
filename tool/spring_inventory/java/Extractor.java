import java.io.IOException;
import java.io.InputStream;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.zip.ZipEntry;
import java.util.zip.ZipFile;

import org.springframework.asm.ClassReader;
import org.springframework.asm.ClassVisitor;
import org.springframework.asm.FieldVisitor;
import org.springframework.asm.MethodVisitor;
import org.springframework.asm.Opcodes;

/**
 * Lists the public API of jars for tool/spring_inventory, with the ASM that
 * spring-core repackages (no build of its own):
 *
 * <pre>
 * java -cp spring-core-7.1.0.jar Extractor.java OUT_DIR JAR...
 * </pre>
 *
 * For every jar, OUT_DIR/NAME.api.tsv gets a line per public type
 * ({@code C}), and per public or protected constructor, method
 * ({@code M}) and field ({@code F}) of it:
 *
 * <pre>
 * C  type  kind  flags  superclass  interfaces
 * M  type  name  descriptor  flags
 * F  type  name  descriptor  flags
 * </pre>
 *
 * A type is its binary name with dots ({@code org.example.Outer$Inner});
 * kind is {@code class}, {@code interface}, {@code annotation}, {@code enum}
 * or {@code record}; flags are words ({@code abstract}, {@code final},
 * {@code static}, {@code protected}, {@code deprecated}, {@code enum}).
 * Synthetic members, bridges, static initializers, anonymous and local
 * classes are left out. The jar's configuration metadata
 * ({@code META-INF/spring-configuration-metadata.json}) is copied to
 * NAME.metadata.json, its auto-configurations
 * ({@code META-INF/spring/...AutoConfiguration.imports}) to
 * NAME.autoconfigurations.
 */
public class Extractor {

  private static final String METADATA = "META-INF/spring-configuration-metadata.json";

  private static final String AUTO_CONFIGURATIONS =
      "META-INF/spring/org.springframework.boot.autoconfigure.AutoConfiguration.imports";

  public static void main(String[] args) throws IOException {
    Path out = Path.of(args[0]);
    Files.createDirectories(out);
    for (int i = 1; i < args.length; i++) {
      extract(Path.of(args[i]), out);
    }
  }

  private static void extract(Path jar, Path out) throws IOException {
    String name = jar.getFileName().toString().replaceFirst("\\.jar$", "");
    List<String> lines = new ArrayList<>();
    try (ZipFile zip = new ZipFile(jar.toFile())) {
      for (ZipEntry entry : Collections.list(zip.entries())) {
        String path = entry.getName();
        if (isApiClass(path)) {
          try (InputStream in = zip.getInputStream(entry)) {
            new ClassReader(in).accept(new ApiVisitor(lines),
                ClassReader.SKIP_CODE | ClassReader.SKIP_FRAMES | ClassReader.SKIP_DEBUG);
          }
        } else if (path.equals(METADATA)) {
          copy(zip, entry, out.resolve(name + ".metadata.json"));
        } else if (path.equals(AUTO_CONFIGURATIONS)) {
          copy(zip, entry, out.resolve(name + ".autoconfigurations"));
        }
      }
    }
    Collections.sort(lines);
    Files.write(out.resolve(name + ".api.tsv"), lines);
  }

  private static boolean isApiClass(String path) {
    return path.endsWith(".class")
        && !path.startsWith("META-INF/")
        && !path.endsWith("module-info.class")
        && !path.endsWith("package-info.class");
  }

  private static void copy(ZipFile zip, ZipEntry entry, Path target) throws IOException {
    try (InputStream in = zip.getInputStream(entry)) {
      Files.copy(in, target, StandardCopyOption.REPLACE_EXISTING);
    }
  }

  /** Writes the lines of one class, when it is public API. */
  private static final class ApiVisitor extends ClassVisitor {
    private final List<String> lines;
    private String type;
    private boolean finalType;

    ApiVisitor(List<String> lines) {
      super(Opcodes.ASM9);
      this.lines = lines;
    }

    @Override
    public void visit(int version, int access, String name, String signature,
        String superName, String[] interfaces) {
      if ((access & Opcodes.ACC_PUBLIC) == 0 || (access & Opcodes.ACC_SYNTHETIC) != 0
          || isAnonymousOrLocal(name)) {
        return;
      }
      type = name.replace('/', '.');
      finalType = (access & Opcodes.ACC_FINAL) != 0;
      List<String> names = new ArrayList<>();
      if (interfaces != null) {
        for (String each : interfaces) {
          names.add(each.replace('/', '.'));
        }
      }
      lines.add(String.join("\t", "C", type, kind(access), flags(access, false),
          superName == null ? "" : superName.replace('/', '.'), String.join(",", names)));
    }

    @Override
    public MethodVisitor visitMethod(int access, String name, String descriptor,
        String signature, String[] exceptions) {
      if (type != null && visible(access) && (access & Opcodes.ACC_BRIDGE) == 0
          && !name.equals("<clinit>")) {
        lines.add(String.join("\t", "M", type, name, descriptor, flags(access, true)));
      }
      return null;
    }

    @Override
    public FieldVisitor visitField(int access, String name, String descriptor,
        String signature, Object value) {
      if (type != null && visible(access)) {
        lines.add(String.join("\t", "F", type, name, descriptor, flags(access, true)));
      }
      return null;
    }

    private boolean visible(int access) {
      if ((access & Opcodes.ACC_SYNTHETIC) != 0) {
        return false;
      }
      return (access & Opcodes.ACC_PUBLIC) != 0
          || ((access & Opcodes.ACC_PROTECTED) != 0 && !finalType);
    }

    private static boolean isAnonymousOrLocal(String name) {
      int dollar = name.lastIndexOf('$');
      return dollar >= 0 && dollar + 1 < name.length()
          && Character.isDigit(name.charAt(dollar + 1));
    }

    private static String kind(int access) {
      if ((access & Opcodes.ACC_ANNOTATION) != 0) {
        return "annotation";
      }
      if ((access & Opcodes.ACC_INTERFACE) != 0) {
        return "interface";
      }
      if ((access & Opcodes.ACC_ENUM) != 0) {
        return "enum";
      }
      if ((access & Opcodes.ACC_RECORD) != 0) {
        return "record";
      }
      return "class";
    }

    private static String flags(int access, boolean member) {
      List<String> words = new ArrayList<>();
      if ((access & Opcodes.ACC_ABSTRACT) != 0 && member) {
        words.add("abstract");
      }
      if ((access & Opcodes.ACC_ABSTRACT) != 0 && !member
          && (access & Opcodes.ACC_INTERFACE) == 0) {
        words.add("abstract");
      }
      if ((access & Opcodes.ACC_FINAL) != 0) {
        words.add("final");
      }
      if ((access & Opcodes.ACC_STATIC) != 0) {
        words.add("static");
      }
      if ((access & Opcodes.ACC_PROTECTED) != 0) {
        words.add("protected");
      }
      if ((access & Opcodes.ACC_DEPRECATED) != 0) {
        words.add("deprecated");
      }
      if ((access & Opcodes.ACC_ENUM) != 0 && member) {
        words.add("enum");
      }
      return String.join(",", words);
    }
  }
}
