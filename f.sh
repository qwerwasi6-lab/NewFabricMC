#!/usr/bin/dash
cd /home/user
export LD_LIBRARY_PATH=/usr/lib/x86_64-linux-gnu:/lib/x86_64-linux-gnu:/usr/share/swirl-mc/lib
L=/home/user/.minecraft/libraries
exec > /home/user/minecraft.log 2>&1

# 2-core stall test: change this number, run on 2 cores, keep the log
#   0 = no extra flags
#   1 = UseMembar (thread state sync / mprotect)
#   2 = interpreter only, no JIT (very slow)
#   3 = Java sizes its thread pools for 1 CPU
TEST=1
EXTRA=
case "$TEST" in
  1) EXTRA="-XX:+UseMembar" ;;
  2) EXTRA="-Xint" ;;
  3) EXTRA="-XX:ActiveProcessorCount=1" ;;
esac

CP=
N=0
for f in "$L"/*/*/*.jar "$L"/*/*/*/*.jar "$L"/*/*/*/*/*.jar "$L"/*/*/*/*/*/*.jar "$L"/*/*/*/*/*/*/*.jar; do
  [ -f "$f" ] || continue
  case "$f" in
    */org/lwjgl/*/3.2.2/*) ;;
    */org/lwjgl/*) continue ;;
    */net/fabricmc/*|*/org/ow2/asm/*|*/com/mojang/minecraft/*) continue ;;
  esac
  CP="$CP$f:"
  N=$((N+1))
done
GAME=/home/user/.minecraft/versions/1.16.5/1.16.5.jar
[ -f "$GAME" ] || GAME=$L/com/mojang/minecraft/1.16.5/minecraft-1.16.5-client.jar
echo "DEBUG jars found: $N"
echo "DEBUG game jar: $GAME"
echo "DEBUG test: $TEST $EXTRA"
for n in com/ibm/icu/icu4j com/google/guava/guava com/google/code/gson/gson com/mojang/authlib com/mojang/brigadier com/mojang/datafixerupper com/mojang/javabridge com/mojang/patchy com/mojang/text2speech net/sf/jopt-simple/jopt-simple io/netty/netty-all it/unimi/dsi/fastutil org/apache/commons/commons-lang3 org/apache/commons/commons-compress commons-io/commons-io commons-codec/commons-codec commons-logging/commons-logging org/apache/httpcomponents/httpclient org/apache/httpcomponents/httpcore org/apache/logging/log4j/log4j-api org/apache/logging/log4j/log4j-core net/java/dev/jna/jna net/java/dev/jna/platform oshi-project/oshi-core org/lwjgl/lwjgl org/lwjgl/lwjgl-glfw org/lwjgl/lwjgl-openal org/lwjgl/lwjgl-opengl org/lwjgl/lwjgl-stb org/lwjgl/lwjgl-jemalloc org/lwjgl/lwjgl-tinyfd; do
  case "$CP" in
    */libraries/$n/*) ;;
    *) echo "DEBUG missing: $n" ;;
  esac
done
# ---- Fabric ------------------------------------------------------------
# On when Fabric Loader is in libraries/ and mods/ holds at least one .jar.

# newer A B: true if version A is higher than B (dot-separated numbers)
newer() {
  a=$1. b=$2.
  while [ -n "$a$b" ]; do
    x=${a%%.*} y=${b%%.*}
    a=${a#*.} b=${b#*.}
    x=${x%%[!0-9]*} y=${y%%[!0-9]*}
    [ "${x:-0}" -gt "${y:-0}" ] && return 0
    [ "${x:-0}" -lt "${y:-0}" ] && return 1
  done
  return 1
}

# add the highest version of one artifact folder to FCP
add_latest() {
  best= bv=
  for d in "$1"/*/; do
    d=${d%/}
    v=${d##*/}
    j="$d/${1##*/}-$v.jar"
    [ -f "$j" ] || continue
    if [ -z "$best" ] || newer "$v" "$bv"; then best=$j bv=$v; fi
  done
  [ -n "$best" ] && FCP="$FCP$best:"
}

MAIN=net.minecraft.client.main.Main
FABRIC=
MODS=0
for f in /home/user/.minecraft/mods/*.jar; do
  [ -f "$f" ] && MODS=$((MODS+1))
done
FCP=
for d in "$L"/net/fabricmc/* "$L"/org/ow2/asm/*; do
  [ -d "$d" ] || continue
  case "$d" in */intermediary) continue ;; esac
  add_latest "$d"
done
# intermediary must match the game version exactly
MAP="$L/net/fabricmc/intermediary/1.16.5/intermediary-1.16.5.jar"
if [ "$MODS" -gt 0 ]; then
  case "$FCP" in
    */fabric-loader/*)
      if [ -f "$MAP" ]; then
        CP="$CP$FCP$MAP:"
        MAIN=net.fabricmc.loader.impl.launch.knot.KnotClient
        FABRIC="-Dfabric.gameJarPath=$GAME"
        echo "DEBUG fabric: on, $MODS mod jar(s)"
      else
        echo "DEBUG fabric: off, missing $MAP"
      fi ;;
    *) echo "DEBUG fabric: off, $MODS mod jar(s) but no Fabric Loader in libraries" ;;
  esac
else
  echo "DEBUG fabric: off, no mods"
fi

(sleep 240; kill -3 $$; sleep 30; kill -3 $$) &
export LD_PRELOAD=/usr/share/swirl-mc/lib/librmdirfix.so
exec /usr/share/swirl-mc/jre/bin/java -XX:+IgnoreUnrecognizedVMOptions $EXTRA -Xmx3G -XX:+UseSerialGC -Xshare:off -XX:-UsePerfData -XX:TieredStopAtLevel=1 -Djna.nounpack=true -Djna.nosys=true -Dlog4j2.formatMsgNoLookups=true -Djava.net.preferIPv4Stack=true -Duser.home=/home/user -Duser.name=swirl -Dorg.lwjgl.librarypath=/usr/share/swirl-mc/natives -Djava.library.path=/usr/share/swirl-mc/natives -Dorg.lwjgl.glfw.libname=/usr/share/swirl-mc/libglfw.so.3 -Dorg.lwjgl.opengl.libname=/usr/share/swirl-mc/libglfw.so.3 ${FABRIC:+"$FABRIC"} -cp "$CP$GAME" $MAIN --username Player --version 1.16.5 --gameDir /home/user/.minecraft --assetsDir /home/user/.minecraft/assets --assetIndex 1.16 --uuid 00000000000000000000000000000000 --accessToken 0 --userType legacy --versionType release
