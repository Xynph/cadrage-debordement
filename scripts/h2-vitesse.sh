mkdir -p /tmp/apres; cp -r native/godot/ui /tmp/apres/; cp -r native/godot/guide /tmp/apres/
for k in 1 2 3 4; do
 cp -r avant/native/godot/. native/godot/; echo "AVANT $(node tests/godot-portraits-prechauffage.cjs 2>&1 | grep -h CD_PRECHAUFFAGE)"
 cp -r /tmp/apres/. native/godot/; echo "APRES $(node tests/godot-portraits-prechauffage.cjs 2>&1 | grep -h CD_PRECHAUFFAGE)"
done
echo "ERROR: fin de mesure"; exit 1
