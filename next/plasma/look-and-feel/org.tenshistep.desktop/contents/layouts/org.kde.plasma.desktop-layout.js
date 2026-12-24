var panel = new Panel;
panel.location = "bottom";
panel.alignment = "center";
panel.lengthMode = "fit";
panel.floating = true;
panel.hiding = "none";
panel.height = 86;
var menu = panel.addWidget("org.kde.plasma.kicker");
menu.currentConfigGroup = ["General"];
menu.writeConfig("icon", "tenshistep");
panel.addWidget("org.tenshistep.frontpanel");
panel.addWidget("org.kde.plasma.systemtray");

var bar = new Panel;
bar.location = "top";
bar.lengthMode = "fill";
bar.floating = false;
bar.hiding = "none";
bar.height = 28;
bar.addWidget("org.tenshistep.taskbar");

var all = desktops();
for (var i = 0; i < all.length; i++) {
    all[i].wallpaperPlugin = "org.kde.color";
    all[i].currentConfigGroup = ["Wallpaper", "org.kde.color", "General"];
    all[i].writeConfig("Color", "#555577");
}
