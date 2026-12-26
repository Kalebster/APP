#!/bin/bash
# Temporary: the images in the log, in base64.
for jpg in build/imagens/*.jpg; do
  [ -f "$jpg" ] || continue
  n="$(basename "$jpg" .jpg)"
  base64 -i "$jpg" | fold -w 3000 | sed "s/^/IMAGEM|$n|/"
done
