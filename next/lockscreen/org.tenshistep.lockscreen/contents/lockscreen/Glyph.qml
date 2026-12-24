import QtQuick
// Embossed restart and power marks: light offset below, dark on top.
Canvas {
    property string kind
    anchors.fill: parent
    onPaint: {
        const c = getContext("2d"); c.reset(); c.lineCap = "butt";
        const draw = (o, col) => {
            c.save(); c.translate(o, o); c.strokeStyle = col; c.fillStyle = col; c.lineWidth = 2.6; c.beginPath();
            if (kind === "restart") {
                c.moveTo(3, 3); c.lineTo(13, 22); c.lineTo(20, 9); c.stroke();
                c.beginPath(); c.moveTo(23, 4); c.lineTo(15, 9); c.lineTo(22, 14); c.fill();
                c.fillRect(3, 24, 22, 2.6);
            } else if (kind === "keyboard") {
                c.lineWidth = 2; c.strokeRect(2, 7, 24, 15);
                for (let y = 10; y < 17; y += 3) for (let x = 5; x < 23; x += 3) c.fillRect(x, y, 2, 2);
                c.fillRect(8, 18.5, 12, 2);
            } else {
                c.arc(14, 14, 11, 0, 2 * Math.PI); c.stroke(); c.fillRect(12.4, 6, 3.4, 16);
            }
            c.restore();
        };
        draw(1.2, "#e0e0e0"); draw(0, "#3c3c3c");
    }
}
