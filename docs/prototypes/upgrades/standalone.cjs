// Produce a single file that also works offline, without the full game checkout.
const fs = require('node:fs');
const path = require('node:path');
const read = name => fs.readFileSync(path.join(__dirname,name));
const sounds = {};
for (const name of ['rank-1','unlock','breakthrough']) {
  sounds[name] = 'data:audio/ogg;base64,' + read('../../../godot/assets/audio/tree-' + name + '.vorbis').toString('base64');
}
const output = read('index.html').toString()
  .replace(/<link rel="stylesheet" href="([^"]+)">/g, (_, file) => '<style>'+read(file)+'</style>')
  .replace(/<script src="([^"]+)"><\/script>/g, (_, file) => '<script>'+read(file)+'</script>')
  .replace("new Audio('../../../godot/assets/audio/tree-' + name + '.vorbis')", () => 'new Audio('+JSON.stringify(sounds)+'[name])');
const dir = path.join(__dirname,'../../../agent-tmp');
fs.mkdirSync(dir, { recursive:true });
fs.writeFileSync(path.join(dir,'upgrades.html'),output);
