#!/bin/bash
# Серия снимков макета ART-085 v3 (tmp-maket/). Не коммитить.
set -u
G="/d/Godot/Godot_v4.7.2-stable_win64.exe"
ARGS="--path . --rendering-method gl_compatibility --rendering-driver opengl3"
cd /d/AI/DeepDive
for res in 1280x720 1600x720; do
  "$G" $ARGS --resolution $res -s tools/maket085_shot.gd -- tmp-maket/m085-s1-$res.png scena=1 > tmp-maket/log-s1-$res.txt 2>&1
  echo "s1 $res exit=$?"
  "$G" $ARGS --resolution $res -s tools/maket085_shot.gd -- tmp-maket/m085-s2-$res.png scena=2 scena_t=4 > tmp-maket/log-s2-$res.txt 2>&1
  echo "s2 $res exit=$?"
  "$G" $ARGS --resolution $res -s tools/maket085_shot.gd -- tmp-maket/m085-s2z-$res.png scena=2 scena_t=4 zamer=nos > tmp-maket/log-s2z-$res.txt 2>&1
  echo "s2z $res exit=$?"
  "$G" $ARGS --resolution $res -s tools/maket085_shot.gd -- tmp-maket/m085-s3-$res.png scena=3 > tmp-maket/log-s3-$res.txt 2>&1
  echo "s3 $res exit=$?"
done
"$G" $ARGS --resolution 1280x720 -s tools/maket085_shot.gd -- tmp-maket/m085-vnutri-lyuk.png glaza=0,1.65,-2.5,0,-5 > tmp-maket/log-v1.txt 2>&1
echo "v1 exit=$?"
"$G" $ARGS --resolution 1280x720 -s tools/maket085_shot.gd -- tmp-maket/m085-vnutri-sonar.png glaza=0,1.65,-4.0,0,-8 > tmp-maket/log-v2.txt 2>&1
echo "v2 exit=$?"
"$G" $ARGS --resolution 1280x720 -s tools/maket085_shot.gd -- tmp-maket/m085-vnutri-inz.png glaza=-2.65,1.65,-7.15,-37,-12 > tmp-maket/log-v3.txt 2>&1
echo "v3 exit=$?"
"$G" $ARGS --resolution 1280x720 -s tools/maket085_shot.gd -- tmp-maket/m085-snaruži-scena2.png scena=2 vokrug=22,6,35 hud=0 > tmp-maket/log-x1.txt 2>&1
echo "x1 exit=$?"
"$G" $ARGS --resolution 1280x720 -s tools/maket085_shot.gd -- tmp-maket/m085-snaruži-vrata.png ship=-100,-58,-252,0 vokrug=30,8,30 hud=0 > tmp-maket/log-x2.txt 2>&1
echo "x2 exit=$?"
