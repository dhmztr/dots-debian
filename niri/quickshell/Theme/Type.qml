pragma Singleton
import QtQuick

QtObject {
    readonly property string face: "Iosevka Nerd Font"
    readonly property int xs:  10   // was 9: unreadable at scale 1 on 2560x1600
    readonly property int sm:  12
    readonly property int md:  12
    readonly property int lg:  14
    readonly property int xl:  18
    readonly property int xxl: 24
}
