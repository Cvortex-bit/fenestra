import QtQuick 2.15
import calamares.slideshow 1.0

Presentation {
    id: presentation

    property int slideIndex: 0
    readonly property var slides: [
        {
            title: "Welcome to Fenestra OS 1.0",
            body: "A Debian 13 (trixie) desktop tailored with a familiar Windows 11 layout, centered taskbar, and smooth KDE Plasma 6 performance."
        },
        {
            title: "Run Windows Apps with Wine",
            body: "Double-click .exe or .msi installers directly, or use winetricks, winecfg, and cmd/regedit shortcuts from the terminal."
        },
        {
            title: "Ready for Everyday Use",
            body: "Built-in PipeWire audio, Bluetooth, Firefox ESR, Dolphin file manager, and non-free hardware firmware out of the box."
        }
    ]

    function onActivate() {
        slideTimer.start()
    }

    function onLeave() {
        slideTimer.stop()
    }

    Timer {
        id: slideTimer
        interval: 8000
        repeat: true
        onTriggered: presentation.slideIndex = (presentation.slideIndex + 1) % presentation.slides.length
    }

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0b1224" }
            GradientStop { position: 1.0; color: "#15254d" }
        }

        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - 80, 560)
            spacing: 20

            Image {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 96
                height: 96
                source: "logo.png"
                fillMode: Image.PreserveAspectFit
                smooth: true
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: presentation.slides[presentation.slideIndex].title
                color: "#ffffff"
                font.pixelSize: 24
                font.bold: true
                wrapMode: Text.WordWrap
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: presentation.slides[presentation.slideIndex].body
                color: "#c7d6ff"
                font.pixelSize: 14
                wrapMode: Text.WordWrap
            }
        }
    }
}
