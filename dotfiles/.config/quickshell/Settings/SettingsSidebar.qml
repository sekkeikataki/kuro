import "../Modules"
import "../Services"
import QtQuick
import QtQuick.Layouts

Rectangle {
    // Connectivity
    // System
    // Personalization
    // Applications & Processes
    // Maintenance & Security

    id: sidebar

    function focusSearch() {
        searchField.forceActiveFocus()
        searchField.selectAll()
    }

    // Full static index of settings pages with extensive keyword tagging for Windows-inspired fuzzy search
    readonly property var allPages: [{
        "name": "Network",
        "icon": "󰖩",
        "category": "Connectivity",
        "keywords": "wifi internet connection ethernet ip address proxy dns online"
    }, {
        "name": "Vpn",
        "icon": "󰦝",
        "category": "Connectivity",
        "keywords": "vpn network proxies wireguard openvpn l2tp cisco environment socks5 http proxy tunnel proxy gateway"
    }, {
        "name": "Bluetooth",
        "icon": "󰂯",
        "category": "Connectivity",
        "keywords": "blue tooth pair connection wireless share transfers head phone speaker"
    }, {
        "name": "Hosts",
        "icon": "󰚏",
        "category": "Connectivity",
        "keywords": "hosts dns mapping redirect address local domain router server override etc"
    }, {
        "name": "Shares",
        "icon": "󰖟",
        "category": "Connectivity",
        "keywords": "network shares samba nfs sshfs mounts fstab connection nas remote storage files"
    }, {
        "name": "Printers",
        "icon": "󰐪",
        "category": "Connectivity",
        "keywords": "printers scanners cups queue pdf virtual scan print hardware job cancel default lpadmin"
    }, {
        "name": "Displays",
        "icon": "󰍹",
        "category": "System",
        "keywords": "monitor screen resolution dual hz display frequency scale rotation"
    }, {
        "name": "Workspaces",
        "icon": "󰍹",
        "category": "System",
        "keywords": "workspace workspaces monitor lock pin assign drag display screens"
    }, {
        "name": "Audio",
        "icon": "󰕾",
        "category": "System",
        "keywords": "sound volume speakers output input microphone recording volume device sink"
    }, {
        "name": "Input",
        "icon": "󰌌",
        "category": "System",
        "keywords": "mouse touchpad keyboard layouts repeat speed scroll tapping pointer sensitive sensitivity"
    }, {
        "name": "Notifications",
        "icon": "󰂚",
        "category": "System",
        "keywords": "notifications alert sounds do not disturb dnd mute silence bell popup toast"
    }, {
        "name": "Accounts",
        "icon": "󰀄",
        "category": "System",
        "keywords": "user account profile groups sudo wheel shell login session privileges"
    }, {
        "name": "Groups",
        "icon": "󰒃",
        "category": "System",
        "keywords": "groups permissions sudo wheel docker libvirt privilege membership access"
    }, {
        "name": "Terminal",
        "icon": "󰆍",
        "category": "System",
        "keywords": "terminal shell bash zsh fish prompt starship omz omf alias shortcuts customizer settings"
    }, {
        "name": "Accessibility",
        "icon": "󰋗",
        "category": "System",
        "keywords": "accessibility cursor size text scaling animations blur contrast motion reduce border"
    }, {
        "name": "Keybinds",
        "icon": "󰌌",
        "category": "System",
        "keywords": "keyboard shortcuts keybinds hotkeys bindings hyprland super mod keys dispatcher"
    }, {
        "name": "Locale",
        "icon": "󰗊",
        "category": "System",
        "keywords": "locale language region keyboard layout country format date number currency translation"
    }, {
        "name": "Env",
        "icon": "󰘔",
        "category": "System",
        "keywords": "environment variables env path pam shell systemd custom profile printenv"
    }, {
        "name": "Performance",
        "icon": "󰓅",
        "category": "System",
        "keywords": "cpu ram frequency speed hardware system battery power resource usage info"
    }, {
        "name": "Hardware",
        "icon": "󰘚",
        "category": "System",
        "keywords": "hardware specs cpu gpu ram motherboard motherboard sensors fan temperature voltage layout slots specs diagnostic"
    }, {
        "name": "Power",
        "icon": "󰐥",
        "category": "System",
        "keywords": "power energy battery sleep timers suspension lid charging limit health charge tlp"
    }, {
        "name": "Storage",
        "icon": "󰋊",
        "category": "System",
        "keywords": "disk space hard drive ssd nvme partitions mount points cleanup zombie appimage"
    }, {
        "name": "Partitions",
        "icon": "󰋊",
        "category": "System",
        "keywords": "disk partition mount point btrfs ext4 nvme ssd hdd lsblk uuid drive hardware"
    }, {
        "name": "Drivers",
        "icon": "󰘚",
        "category": "System",
        "keywords": "drivers kernel modules lsmod lspci blacklist modprobe hardware pci gpu"
    }, {
        "name": "Kernel",
        "icon": "󰘚",
        "category": "System",
        "keywords": "kernel sysctl swappiness tuning latency tweaks files performance sysctl.d vm fs optimization"
    }, {
        "name": "Boot",
        "icon": "󰐥",
        "category": "System",
        "keywords": "boot bootloader grub default timeout kernel cmdline default parameters menu rebuild"
    }, {
        "name": "Display Manager",
        "icon": "󰞔",
        "category": "System",
        "keywords": "display manager login screen sddm gdm lightdm autologin session user theme visuals wallpaper cursor synchronizer"
    }, {
        "name": "Time",
        "icon": "󰥔",
        "category": "System",
        "keywords": "time clock timezone date ntp synchronization locale language region format"
    }, {
        "name": "About",
        "icon": "󰋽",
        "category": "System",
        "keywords": "system specifications kernel version account email developer license cpu model memory arch"
    }, {
        "name": "Remote",
        "icon": "󰒍",
        "category": "System",
        "keywords": "remote desktop ssh sshd vnc rdp sharing security connections wayvnc session clients access"
    }, {
        "name": "Appearance",
        "icon": "󰃟",
        "category": "Personalization",
        "keywords": "dark mode light theme desktop wallpaper bar background visual"
    }, {
        "name": "Wallpaper",
        "icon": "󰸉",
        "category": "Personalization",
        "keywords": "wallpaper background desktop image picture photo hyprpaper swww"
    }, {
        "name": "Theming",
        "icon": "󰃟",
        "category": "Personalization",
        "keywords": "theme look feel engine style widget dolphin cursors icons fonts customization color red green accent primary palette gradient color shade customized hex"
    }, {
        "name": "Fonts",
        "icon": "󰘔",
        "category": "Personalization",
        "keywords": "fonts typography text character sizing style custom family outfit installation flatpak zenity installer google fonts preview download sync"
    }, {
        "name": "Night Light",
        "icon": "󰖔",
        "category": "Personalization",
        "keywords": "night light warmth blue filter eye care gammastep color schedule"
    }, {
        "name": "Apps",
        "icon": "󰀻",
        "category": "Applications",
        "keywords": "applications startup default processes launcher packages installed search binary index"
    }, {
        "name": "Autostart",
        "icon": "󰛓",
        "category": "Applications",
        "keywords": "autostart startup applications boot login runs command start background launch"
    }, {
        "name": "Default Apps",
        "icon": "󰘔",
        "category": "Applications",
        "keywords": "default applications browser file manager editor pdf image video email mime type handler"
    }, {
        "name": "Gaming",
        "icon": "󰊴",
        "category": "Applications",
        "keywords": "game mode performance steam fps overlay optimizations vulkan lutris wine"
    }, {
        "name": "Services",
        "icon": "󱖢",
        "category": "Applications",
        "keywords": "daemon systemd user background run status docker service units systemctl"
    }, {
        "name": "Containers",
        "icon": "󰡨",
        "category": "Applications",
        "keywords": "docker podman container virtualization virtual machine vm virsh libvirt status running start stop restart image"
    }, {
        "name": "Processes",
        "icon": "󰓅",
        "category": "Applications",
        "keywords": "processes task manager cpu ram kill zombie orphan ps workload memory"
    }, {
        "name": "Scheduler",
        "icon": "󰛓",
        "category": "Applications",
        "keywords": "scheduler task automation cron crontab timer job schedule script backup trigger background systemd"
    }, {
        "name": "Repositories",
        "icon": "󰚰",
        "category": "Maintenance & Privacy",
        "keywords": "repositories pacman mirrors aur yay mirrorlist reflector packages chaotic-aur software sources extra core"
    }, {
        "name": "Updates",
        "icon": "󰚰",
        "category": "Maintenance & Privacy",
        "keywords": "updates upgrade packages pacman yay checkupdates system version new security patch"
    }, {
        "name": "Maintenance",
        "icon": "󰚑",
        "category": "Maintenance & Privacy",
        "keywords": "clean cache garbage temporary files pacman yay storage disk recovery optimize"
    }, {
        "name": "Backup",
        "icon": "󰁯",
        "category": "Maintenance & Privacy",
        "keywords": "backup timeshift snapshot btrfs restore recovery points sync rsync system safe"
    }, {
        "name": "Privacy",
        "icon": "󰒃",
        "category": "Maintenance & Privacy",
        "keywords": "security safe block tracking telemetry analytics lock logs policy vaults memory"
    }, {
        "name": "Security",
        "icon": "󰒃",
        "category": "Maintenance & Privacy",
        "keywords": "firewall security ufw ports connection incoming apparmor sandboxing coredump"
    }, {
        "name": "Diagnostics",
        "icon": "󰚔",
        "category": "Maintenance & Privacy",
        "keywords": "debug logs error crash journalctl terminal quickshell diagnostic system report"
    }]
    property var filteredPages: allPages

    color: "transparent"

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        // Sticky Header Area (Title + Search input)
        ColumnLayout {
            Layout.fillWidth: true
            Layout.margins: 14
            Layout.bottomMargin: 8
            spacing: 10

            // Quick Access Pinned Strip
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Repeater {
                    model: [
                        { name: "Theming", icon: "󰏘" },
                        { name: "Wallpaper", icon: "󰸉" },
                        { name: "Displays", icon: "󰍹" },
                        { name: "Audio", icon: "󰕾" },
                        { name: "Network", icon: "󰖩" }
                    ]
                    delegate: Rectangle {
                        readonly property bool isAct: settingsWindow.activePage === modelData.name
                        Layout.fillWidth: true
                        height: 30
                        radius: Theme.radiusSmall
                        color: isAct ? Theme.redBg : (qaHover.hovered ? Theme.surfaceTertiary : Theme.alpha(Theme.fg, 0.04))
                        border.color: isAct ? Theme.red : Theme.glassBorder
                        border.width: 1

                        Text {
                            anchors.centerIn: parent
                            text: modelData.icon
                            font.pixelSize: 13
                            font.family: Theme.monoFont
                            color: isAct ? Theme.red : Theme.fgMuted
                        }

                        HoverHandler { id: qaHover }
                        TapHandler { onTapped: settingsWindow.navigateTo(modelData.name) }
                    }
                }
            }

            // Glass search input box (Ctrl+K)
            Rectangle {
                Layout.fillWidth: true
                height: 32
                radius: Theme.radiusSmall
                color: searchField.activeFocus ? Theme.surfaceTertiary : Theme.alpha(Theme.fg, 0.04)
                border.color: searchField.activeFocus ? Theme.red : Theme.glassBorder
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 8
                    spacing: 6

                    Text {
                        text: "󰍉"
                        font.pixelSize: 13
                        font.family: Theme.monoFont
                        color: searchField.activeFocus ? Theme.red : Theme.fgMuted
                    }

                    TextInput {
                        id: searchField

                        Layout.fillWidth: true
                        font.pixelSize: 12
                        font.family: Theme.fontFamily
                        color: Theme.fg
                        clip: true
                        onAccepted: {
                            if (sidebar.filteredPages.length > 0) {
                                settingsWindow.navigateTo(sidebar.filteredPages[0].name)
                            }
                        }
                        onTextChanged: {
                            var query = text.toLowerCase().trim();
                            if (query === "")
                                sidebar.filteredPages = sidebar.allPages;
                            else
                                sidebar.filteredPages = sidebar.allPages.filter(function(p) {
                                return p.name.toLowerCase().indexOf(query) !== -1 || p.keywords.indexOf(query) !== -1 || (p.category || "").toLowerCase().indexOf(query) !== -1;
                            });
                        }

                        Text {
                            text: "Search (Ctrl+K)..."
                            font.pixelSize: 11
                            font.family: Theme.fontFamily
                            color: Theme.fgDark
                            visible: parent.text === ""
                            anchors.fill: parent
                            verticalAlignment: TextInput.AlignVCenter
                        }

                    }

                    // Clear search text button
                    Text {
                        text: "✕"
                        font.pixelSize: 9
                        font.family: Theme.fontFamily
                        color: Theme.fgMuted
                        visible: searchField.text !== ""

                        TapHandler {
                            onTapped: searchField.text = ""
                        }

                    }

                }

                Behavior on border.color {
                    ColorAnimation {
                        duration: 120
                    }

                }

                Behavior on color {
                    ColorAnimation {
                        duration: 120
                    }

                }

            }

        }

        // Scrollable Pages List
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Flickable {
                id: flickArea

                anchors.fill: parent
                clip: true
                contentHeight: pagesColumn.height
                flickableDirection: Flickable.VerticalFlick
                boundsBehavior: Flickable.StopAtBounds

                Column {
                    id: pagesColumn

                    width: flickArea.width
                    spacing: 2

                    Repeater {
                        model: sidebar.filteredPages

                        delegate: Column {
                            id: delegateCol

                            readonly property bool showCategoryHeader: {
                                if (index === 0)
                                    return true;

                                var prev = sidebar.filteredPages[index - 1];
                                return prev && prev.category !== modelData.category;
                            }

                            width: pagesColumn.width
                            spacing: 2

                            // Category Header
                            Rectangle {
                                width: delegateCol.width
                                height: 30
                                color: "transparent"
                                visible: delegateCol.showCategoryHeader

                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 16
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 6
                                    text: (modelData.category || "General").toUpperCase()
                                    font.pixelSize: 9
                                    font.bold: true
                                    font.family: Theme.fontFamily
                                    color: Theme.red
                                    opacity: 0.65
                                    font.letterSpacing: 1.2
                                }

                            }

                            // Button Item
                            Rectangle {
                                x: 8
                                width: delegateCol.width - 16
                                height: 34
                                radius: Theme.radiusSmall
                                color: settingsWindow.activePage === modelData.name ? Theme.redBg : (btnHover.hovered ? Theme.alpha(Theme.fg, 0.05) : "transparent")
                                border.color: settingsWindow.activePage === modelData.name ? Theme.accentGlow : (btnHover.hovered ? Theme.glassBorder : "transparent")
                                border.width: 1

                                // Active side pill
                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 3
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 3
                                    height: 16
                                    radius: 2
                                    color: Theme.red
                                    visible: settingsWindow.activePage === modelData.name
                                }

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 14
                                    anchors.rightMargin: 10
                                    spacing: 10

                                    Text {
                                        text: modelData.icon
                                        font.pixelSize: 14
                                        color: settingsWindow.activePage === modelData.name ? Theme.red : Theme.fgMuted
                                        font.family: Theme.monoFont
                                    }

                                    Text {
                                        text: modelData.name
                                        font.pixelSize: 12
                                        font.weight: settingsWindow.activePage === modelData.name ? Font.DemiBold : Font.Normal
                                        color: settingsWindow.activePage === modelData.name ? Theme.fg : Theme.fgMuted
                                        font.family: Theme.fontFamily
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                }

                                HoverHandler {
                                    id: btnHover
                                }

                                TapHandler {
                                    onTapped: settingsWindow.navigateTo(modelData.name)
                                }

                                Behavior on color {
                                    ColorAnimation {
                                        duration: 120
                                    }

                                }

                                Behavior on border.color {
                                    ColorAnimation {
                                        duration: 120
                                    }

                                }

                            }

                        }

                    }

                    // Fallback for empty search query results
                    Text {
                        visible: sidebar.filteredPages.length === 0
                        width: pagesColumn.width - 24
                        leftPadding: 16
                        topPadding: 12
                        text: "No settings found"
                        font.pixelSize: 11
                        font.family: Theme.fontFamily
                        font.italic: true
                        color: Theme.fgDark
                        wrapMode: Text.Wrap
                    }

                }

            }

            Scrollbar {
                target: flickArea
                rightMargin: 2
                topMargin: 4
                bottomMargin: 4
            }

        }

    }

    Rectangle {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: 1
        color: Theme.glassBorder
    }

}
