with open("android/native/bass_android.c", "r") as f:
    c = f.read()
c = c.replace('#include <android/log.h>', '#include <stdio.h>')
c = c.replace('#define LOG(...) __android_log_print(ANDROID_LOG_INFO, "KaMBass", __VA_ARGS__)',
              '#define LOG(...) do { printf("[KaMBass] " __VA_ARGS__); printf("\\n"); } while(0)')
with open("ios/native/bass_ios.c", "w") as f:
    f.write(c)

files = [
    "src/KM_Main.pas",
    "src/KM_System.pas",
    "src/render/KM_RenderControl.pas",
    "src/render/KM_RenderTerrain.pas",
    "src/utils/KromOGLUtils.pas",
    "src/utils/KM_CommonUtils.pas",
    "src/utils/KromUtils.pas",
    "src/gui/KM_InterfaceGamePlay.pas",
    "src/gui/KM_InterfaceMapEditor.pas",
    "src/gui/pages_common/KM_GUICommonOptions.pas",
    "src/perflog/KM_DevPerfLog.pas",
    "src/media/KM_Video.pas",
]

for path in files:
    with open(path, "r", encoding="utf-8", errors="surrogateescape") as f:
        s = f.read()
    s = s.replace("{$IFDEF ANDROID}", "{$IF DEFINED(ANDROID) OR DEFINED(IOS)}")
    s = s.replace("{$IFNDEF ANDROID}", "{$IF NOT DEFINED(ANDROID) AND NOT DEFINED(IOS)}")
    s = s.replace("DEFINED(ANDROID)", "(DEFINED(ANDROID) OR DEFINED(IOS))")
    with open(path, "w", encoding="utf-8", errors="surrogateescape") as f:
        f.write(s)

with open("src/ext/dglOpenGL.pas", "r", encoding="utf-8", errors="surrogateescape") as f:
    gl = f.read()
gl = gl.replace("{$IFDEF ANDROID}        // Android: GL is provided by gl4es, no X11/GLX",
                "{$IF DEFINED(ANDROID) OR DEFINED(IOS)} // Android/iOS: GL is provided by gl4es")
gl = gl.replace("OPENGL_LIBNAME = {$IFDEF ANDROID}'libGL.so'{$ELSE}'libGL.so.1'{$ENDIF};",
                "OPENGL_LIBNAME = {$IFDEF IOS}''{$ELSE}{$IFDEF ANDROID}'libGL.so'{$ELSE}'libGL.so.1'{$ENDIF}{$ENDIF};")
gl = gl.replace("GLU_LIBNAME = {$IFDEF ANDROID}'libGLU.so'{$ELSE}'libGLU.so.1'{$ENDIF};",
                "GLU_LIBNAME = {$IFDEF IOS}''{$ELSE}{$IFDEF ANDROID}'libGLU.so'{$ELSE}'libGLU.so.1'{$ENDIF}{$ENDIF};")
gl = gl.replace("LibraryLib = {$IFDEF DGL_ANDROID} 'libdl.so'{$ELSE}{$IFDEF Linux} 'libdl.so.2'{$ELSE} 'c'{$ENDIF}{$ENDIF};",
                "LibraryLib = {$IFDEF IOS}'c'{$ELSE}{$IFDEF DGL_ANDROID} 'libdl.so'{$ELSE}{$IFDEF Linux} 'libdl.so.2'{$ELSE} 'c'{$ENDIF}{$ENDIF}{$ENDIF};")
gl = gl.replace("Result := dlopen(Name, RTLD_LAZY);",
                "if (Name = nil) or (Name[0] = #0) then Result := dlopen(nil, RTLD_LAZY) else Result := dlopen(Name, RTLD_LAZY);")
with open("src/ext/dglOpenGL.pas", "w", encoding="utf-8", errors="surrogateescape") as f:
    f.write(gl)

with open("src/ext/openal.pas", "r", encoding="utf-8", errors="surrogateescape") as f:
    al = f.read()
al = al.replace("{$IF DEFINED(Linux) OR DEFINED(ANDROID)}\n  callibname='libopenal.so';",
                "{$IFDEF IOS}\n  callibname='';\n  calutlibname='';\n{$ENDIF}\n{$IF DEFINED(Linux) OR DEFINED(ANDROID)}\n  callibname='libopenal.so';")
al = al.replace("Result := TALLibHandle(LoadLibraryEx(Name, RTLD_LAZY));",
                "if (Name = nil) or (Name[0] = #0) then Result := TALLibHandle(LoadLibraryEx(nil, RTLD_LAZY)) else Result := TALLibHandle(LoadLibraryEx(Name, RTLD_LAZY));")
with open("src/ext/openal.pas", "w", encoding="utf-8", errors="surrogateescape") as f:
    f.write(al)

with open("src/ext/bass.pas", "r", encoding="utf-8", errors="surrogateescape") as f:
    bs = f.read()
bs = bs.replace("external bassdll;", "{$IFDEF IOS}external;{$ELSE}external bassdll;{$ENDIF}")
with open("src/ext/bass.pas", "w", encoding="utf-8", errors="surrogateescape") as f:
    f.write(bs)

print("Pascal izvorni fajlovi uspesno prilagodjeni za iOS!")
