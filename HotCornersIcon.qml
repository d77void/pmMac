import QtQuick
import QtQuick.Shapes

Shape {
    id: icon
    required property color strokeColor
    implicitWidth: 16
    implicitHeight: 20
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeColor: icon.strokeColor
        strokeWidth: 1.8
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        startX: 2
        startY: 8
        PathLine { x: 2; y: 6.5 }
        PathQuad { x: 4; y: 4.5; controlX: 2; controlY: 4.5 }
        PathLine { x: 6; y: 4.5 }

        PathMove { x: 10; y: 4.5 }
        PathLine { x: 12; y: 4.5 }
        PathQuad { x: 14; y: 6.5; controlX: 14; controlY: 4.5 }
        PathLine { x: 14; y: 8 }

        PathMove { x: 2; y: 12 }
        PathLine { x: 2; y: 13.5 }
        PathQuad { x: 4; y: 15.5; controlX: 2; controlY: 15.5 }
        PathLine { x: 6; y: 15.5 }

        PathMove { x: 10; y: 15.5 }
        PathLine { x: 12; y: 15.5 }
        PathQuad { x: 14; y: 13.5; controlX: 14; controlY: 15.5 }
        PathLine { x: 14; y: 12 }
    }
}
