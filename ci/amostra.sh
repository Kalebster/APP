#!/bin/bash
# Temporary: samples the app when the iPhone was told to open or close more than 10 s ago and the test is still
# waiting for the window, and again at 22 s; then ends the app.
name="$1"; sampled=""
while :; do
  step="$(cat /tmp/iron-passo.txt 2>/dev/null)"
  if [ "${step#virando}" != "$step" ]; then
    since="$(stat -f %m /tmp/iron-passo.txt)"; age=$(( $(date +%s) - since ))
    pid="$(pgrep -f 'IronFlow.app/IronFlow' | head -1)"
    if [ $age -ge 10 ] && [ -n "$pid" ] && [ "$sampled" != "$since" ]; then
      sampled="$since"; stamp="$(date +%H%M%S)"
      echo "AMOSTRA|$name|$stamp|$step|$age s|cpu $(ps -o %cpu= -p "$pid")" >> build/amostras.txt
      sample "$pid" 3 -mayDie -file "build/amostra-$name-$stamp-a.txt" > /dev/null 2>&1
    elif [ $age -ge 24 ] && [ -n "$pid" ]; then
      stamp="$(date +%H%M%S)"
      echo "AMOSTRA|$name|$stamp|$step|$age s|cpu $(ps -o %cpu= -p "$pid")|terminado" >> build/amostras.txt
      sample "$pid" 2 -mayDie -file "build/amostra-$name-$stamp-b.txt" > /dev/null 2>&1
      echo "terminado" > /tmp/iron-passo.txt; kill -9 "$pid"
    fi
  fi
  if [ "${step#virado}" != "$step" ]; then
    since="$(stat -f %m /tmp/iron-passo.txt)"; age=$(( $(date +%s) - since ))
    pid="$(pgrep -f 'IronFlow.app/IronFlow' | head -1)"
    if [ $age -ge 40 ] && [ -n "$pid" ] && [ "$waited" != "$since" ]; then
      waited="$since"; stamp="$(date +%H%M%S)"
      echo "AMOSTRA|$name|$stamp|parado: $step|$age s|cpu $(ps -o %cpu= -p "$pid")" >> build/amostras.txt
      sample "$pid" 3 -mayDie -file "build/amostra-$name-$stamp-p.txt" > /dev/null 2>&1
    fi
  fi
  sleep 1
done
