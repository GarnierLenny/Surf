// Generated from native/Surf/SeaRigs.swift by a one-off converter (same shapes, same numbers). Don't edit by hand.
package com.garnierlenny.surf

import android.graphics.Path

private val clip_clown: Path = P { M(-17.5, 0.0); C(-17.5, -5.52, -10.56, -10.0, -2.0, -10.0); C(6.56, -10.0, 13.5, -5.52, 13.5, 0.0); C(13.5, 5.52, 6.56, 10.0, -2.0, 10.0); C(-10.56, 10.0, -17.5, 5.52, -17.5, 0.0); Z() }
private val clip_bfly: Path = P { M(-10.0, 0.0); C(-10.0, -6.63, -4.85, -12.0, 1.5, -12.0); C(7.85, -12.0, 13.0, -6.63, 13.0, 0.0); C(13.0, 6.63, 7.85, 12.0, 1.5, 12.0); C(-4.85, 12.0, -10.0, 6.63, -10.0, 0.0); Z() }
private val clip_dol_f: Path = P { M(-26.0, -26.0); L(2.3, -26.0); L(2.3, 26.0); L(-26.0, 26.0); Z() }
private val clip_dol_r: Path = P { M(2.0, -26.0); L(26.0, -26.0); L(26.0, 26.0); L(2.0, 26.0); Z() }
private val clip_man_l: Path = P { M(-30.0, -30.0); L(-8.5, -30.0); L(-8.5, 30.0); L(-30.0, 30.0); Z() }
private val clip_man_r: Path = P { M(8.5, -30.0); L(30.0, -30.0); L(30.0, 30.0); L(8.5, 30.0); Z() }
private val clip_man_c: Path = P { M(-8.8, -30.0); L(8.8, -30.0); L(8.8, 30.0); L(-8.8, 30.0); Z() }

object SeaRigs {
    val clownfish: Rig = run {
        val parts = mutableListOf<RigPart>()
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(10.5, -3.0); C(15.0, -4.5, 18.5, -9.5, 21.5, -9.0); C(23.6, -4.0, 23.6, 4.0, 21.5, 9.0); C(18.5, 9.5, 15.0, 4.5, 10.5, 3.0); Z() }, color = 0xFFd9571c.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 11.0, y = 0.0, a = 15.0, t = 0.35, d = 0.0)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-10.0, -8.5); C(-8.0, -13.5, -2.0, -15.5, 3.0, -12.5); C(4.0, -14.5, 8.0, -13.0, 9.5, -7.5); Z() }, color = 0xFFd9571c.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 0.0, y = -8.0, a = 4.0, t = 0.35, d = -0.17)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-6.0, 9.0); C(-5.0, 13.5, 0.0, 14.5, 3.0, 12.5); C(3.5, 11.0, 3.0, 9.5, 2.0, 8.5); Z() }, color = 0xFFd9571c.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = -2.0, y = 9.0, a = -6.0, t = 0.35, d = -0.17)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-17.5, 0.0); C(-17.5, -5.52, -10.56, -10.0, -2.0, -10.0); C(6.56, -10.0, 13.5, -5.52, 13.5, 0.0); C(13.5, 5.52, 6.56, 10.0, -2.0, 10.0); C(-10.56, 10.0, -17.5, 5.52, -17.5, 0.0); Z() }, color = 0xFFff8a3d.toInt()),
            RigShape(path = P { M(-7.5, -12.0); C(-4.8, -4.0, -4.8, 4.0, -7.5, 12.0) }, color = 0xFFffffff.toInt(), clip = clip_clown, stroke = 4.6),
            RigShape(path = P { M(4.0, -12.0); C(7.0, -4.0, 7.0, 4.0, 4.0, 12.0) }, color = 0xFFffffff.toInt(), clip = clip_clown, stroke = 4.6),
            RigShape(path = P { E(-12.6, -2.2, 1.5) }, color = 0xFF241704.toInt()),
        ), motion = null))
        Rig(parts = parts, root = RigMotion(kind = RigKind.swing, x = -17.0, y = 0.0, a = -2.0, t = 0.35, d = 0.0), shiftY = 0.0)
    }

    val parrotfish: Rig = run {
        val parts = mutableListOf<RigPart>()
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(12.5, -2.8); C(16.0, -3.5, 19.0, -8.0, 22.5, -10.5); C(20.8, -4.0, 20.8, 4.0, 22.5, 10.5); C(19.0, 8.0, 16.0, 3.5, 12.5, 2.8); Z() }, color = 0xFFe0679f.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 13.0, y = 0.0, a = 15.0, t = 0.35, d = 0.0)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-9.0, -9.8); C(-6.0, -14.8, 5.0, -15.0, 12.5, -4.5); Z() }, color = 0xFFe0679f.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 1.0, y = -8.0, a = 3.0, t = 0.35, d = -0.17)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(0.0, 10.0); C(2.0, 14.0, 8.0, 13.5, 11.5, 5.0); Z() }, color = 0xFFe0679f.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 5.0, y = 8.0, a = -5.0, t = 0.35, d = -0.17)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-18.0, 0.5); C(-18.5, -6.0, -11.0, -10.8, -2.0, -10.8); C(6.0, -10.8, 11.5, -6.5, 14.5, -2.5); L(14.5, 2.5); C(11.5, 6.5, 6.0, 10.3, -2.0, 10.3); C(-11.0, 10.3, -17.5, 7.0, -18.0, 0.5); Z() }, color = 0xFF35b8a2.toInt()),
            RigShape(path = P { M(-16.5, 4.5); C(-10.0, 8.4, 2.0, 9.0, 12.5, 3.4); C(9.0, 7.6, 3.0, 10.0, -2.0, 10.0); C(-9.0, 10.0, -14.5, 8.0, -16.5, 4.5); Z() }, color = 0xFF8fe0c4.toInt()),
            RigShape(path = P { M(-18.3, 0.6); C(-18.8, -1.8, -17.2, -3.4, -15.2, -3.2); L(-14.6, 3.6); C(-16.6, 4.4, -18.4, 3.0, -18.3, 0.6); Z() }, color = 0xFF1f8a84.toInt()),
            RigShape(path = P { E(-10.4, -3.4, 1.5) }, color = 0xFF241704.toInt()),
        ), motion = null))
        Rig(parts = parts, root = RigMotion(kind = RigKind.swing, x = -18.0, y = 0.0, a = -2.0, t = 0.35, d = 0.0), shiftY = 0.0)
    }

    val lanternfish: Rig = run {
        val parts = mutableListOf<RigPart>()
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(12.5, -1.8); C(15.5, -2.5, 18.5, -6.5, 21.5, -9.0); C(20.5, -3.5, 20.5, 3.5, 21.5, 9.0); C(18.5, 6.5, 15.5, 2.5, 12.5, 1.8); Z() }, color = 0xFF2c4563.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 12.5, y = 0.0, a = 15.0, t = 0.28, d = 0.0)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-3.0, -8.2); C(-1.0, -12.6, 4.0, -12.6, 6.0, -6.8); Z() }, color = 0xFF2c4563.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 1.5, y = -7.5, a = 5.0, t = 0.28, d = -0.14)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(1.0, 7.6); C(2.0, 11.0, 6.5, 10.6, 8.0, 5.5); Z() }, color = 0xFF2c4563.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 4.5, y = 6.5, a = -6.0, t = 0.28, d = -0.14)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-18.0, 0.0); C(-18.0, -5.0, -12.0, -8.5, -4.0, -8.5); C(4.0, -8.5, 10.0, -5.0, 14.0, -1.5); L(14.0, 1.5); C(10.0, 5.0, 4.0, 8.0, -4.0, 8.0); C(-12.0, 8.0, -18.0, 5.0, -18.0, 0.0); Z() }, color = 0xFF41608a.toInt()),
            RigShape(path = P { E(-6.0, 4.3, 1.5) }, color = 0xFF8fe6f2.toInt()),
            RigShape(path = P { E(-0.5, 4.3, 1.5) }, color = 0xFF8fe6f2.toInt()),
            RigShape(path = P { E(5.0, 3.6, 1.5) }, color = 0xFF8fe6f2.toInt()),
            RigShape(path = P { E(10.0, 2.4, 1.5) }, color = 0xFF8fe6f2.toInt()),
            RigShape(path = P { E(-11.6, -2.0, 2.6) }, color = 0xFFdfe9f2.toInt()),
            RigShape(path = P { E(-12.0, -2.0, 1.4) }, color = 0xFF241704.toInt()),
        ), motion = null))
        Rig(parts = parts, root = RigMotion(kind = RigKind.swing, x = -18.0, y = 0.0, a = -2.0, t = 0.28, d = 0.0), shiftY = 0.0)
    }

    val butterflyfish: Rig = run {
        val parts = mutableListOf<RigPart>()
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(11.5, -2.6); C(14.5, -3.0, 17.5, -6.4, 20.0, -7.4); C(21.2, -3.0, 21.2, 3.0, 20.0, 7.4); C(17.5, 6.4, 14.5, 3.0, 11.5, 2.6); Z() }, color = 0xFFdd9a22.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 11.5, y = 0.0, a = 15.0, t = 0.35, d = 0.0)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-6.0, -9.5); C(-4.0, -16.5, 6.0, -18.5, 12.0, -9.5); C(12.6, -7.0, 12.0, -5.0, 11.0, -3.5); Z() }, color = 0xFFdd9a22.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 3.0, y = -8.0, a = 2.5, t = 0.35, d = -0.17)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-3.0, 10.5); C(-1.0, 17.0, 8.0, 17.5, 12.0, 8.5); C(12.5, 6.5, 12.0, 5.0, 11.0, 3.5); Z() }, color = 0xFFdd9a22.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 4.0, y = 8.0, a = -2.5, t = 0.35, d = -0.17)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-8.0, -5.0); C(-12.0, -4.4, -15.6, -2.6, -18.6, -0.2); C(-15.6, 2.0, -12.0, 3.4, -8.0, 4.0); Z() }, color = 0xFFf2cf4e.toInt()),
            RigShape(path = P { M(-10.0, 0.0); C(-10.0, -6.63, -4.85, -12.0, 1.5, -12.0); C(7.85, -12.0, 13.0, -6.63, 13.0, 0.0); C(13.0, 6.63, 7.85, 12.0, 1.5, 12.0); C(-4.85, 12.0, -10.0, 6.63, -10.0, 0.0); Z() }, color = 0xFFf2cf4e.toInt()),
            RigShape(path = P { M(-4.4, -14.0); C(-7.6, -5.0, -7.6, 4.0, -5.0, 14.0) }, color = 0xFF2b1a14.toInt(), clip = clip_bfly, stroke = 3.2),
            RigShape(path = P { E(-6.9, -1.8, 1.1) }, color = 0xFFffffff.toInt()),
        ), motion = null))
        Rig(parts = parts, root = RigMotion(kind = RigKind.swing, x = -18.6, y = 0.0, a = -2.0, t = 0.35, d = 0.0), shiftY = 0.0)
    }

    val turtle: Rig = run {
        val parts = mutableListOf<RigPart>()
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(0.0, 3.5); C(0.0, 9.0, -2.0, 13.0, -5.5, 15.5); C(0.5, 14.5, 4.5, 10.0, 5.5, 5.0); Z() }, color = 0xFF6ea352.toInt()),
        ), motion = RigMotion(kind = RigKind.stroke, x = 2.5, y = 4.0, a = 16.0, t = 2.6, d = -0.5)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(12.0, 2.0); C(15.5, 5.0, 19.5, 6.5, 22.5, 6.0); C(21.0, 9.5, 15.0, 9.5, 10.5, 5.0); Z() }, color = 0xFF8cc46c.toInt()),
        ), motion = RigMotion(kind = RigKind.stroke, x = 11.5, y = 3.5, a = 12.0, t = 2.6, d = -0.9)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-9.0, -1.5); C(-11.5, -6.5, -19.0, -7.0, -21.5, -2.5); C(-22.8, 0.6, -20.0, 3.6, -16.0, 3.4); C(-13.0, 3.4, -10.5, 3.0, -9.0, 1.5); Z() }, color = 0xFF8cc46c.toInt()),
            RigShape(path = P { E(-17.2, -2.6, 1.4) }, color = 0xFF241704.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = -9.0, y = 0.0, a = 4.0, t = 2.6, d = -0.3)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-7.0, 3.5); C(-9.0, 9.0, -13.0, 14.5, -18.5, 17.5); C(-12.5, 18.5, -4.5, 14.5, -0.5, 5.0); Z() }, color = 0xFF8cc46c.toInt()),
        ), motion = RigMotion(kind = RigKind.stroke, x = -3.5, y = 4.0, a = 25.0, t = 2.6, d = 0.0)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-11.0, 2.5); C(-11.0, -6.0, -3.0, -12.5, 4.0, -12.5); C(11.0, -12.5, 17.0, -6.0, 17.0, 2.5); C(8.0, 4.5, -4.0, 4.5, -11.0, 2.5); Z() }, color = 0xFF3f8f5c.toInt()),
            RigShape(path = P { M(4.0, -12.5); C(11.0, -12.5, 17.0, -6.0, 17.0, 2.5); C(13.5, 3.3, 9.5, 3.8, 5.5, 4.0); C(9.0, -1.0, 9.5, -7.5, 4.0, -12.5); Z() }, color = 0xFF2f7549.toInt()),
        ), motion = null))
        Rig(parts = parts, root = null, shiftY = 0.0)
    }

    val dolphin: Rig = run {
        val parts = mutableListOf<RigPart>()
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(17.0, 5.2); C(19.5, 5.0, 21.6, 3.0, 23.4, 4.2); C(22.2, 6.0, 21.6, 8.4, 22.0, 11.8); C(19.4, 10.8, 17.4, 9.0, 16.0, 7.4); Z() }, color = 0xFF587892.toInt()),
            RigShape(path = P { M(-22.5, 4.5); C(-20.0, 3.2, -17.5, 2.6, -15.5, 1.4); C(-14.0, -4.5, -8.0, -9.5, 0.0, -10.2); C(8.0, -10.8, 15.0, -6.5, 18.0, 0.0); C(19.0, 2.0, 19.6, 4.0, 20.0, 6.0); L(16.5, 7.5); C(13.0, 4.2, 9.0, 3.6, 5.0, 5.2); C(-2.0, 8.2, -10.0, 8.6, -15.0, 6.6); C(-18.0, 6.8, -20.5, 6.2, -22.5, 4.5); Z() }, color = 0xFF7193ae.toInt(), clip = clip_dol_r),
            RigShape(path = P { M(-22.5, 4.5); C(-17.0, 5.2, -13.0, 4.2, -9.0, 4.6); C(-3.0, 5.6, 5.0, 3.8, 11.0, 3.8); C(7.0, 4.4, 2.0, 7.6, -6.0, 8.0); C(-12.0, 8.2, -18.0, 6.8, -22.5, 4.5); Z() }, color = 0xFFbcd0de.toInt(), clip = clip_dol_r),
        ), motion = RigMotion(kind = RigKind.skew, x = 2.0, y = 0.0, a = 12.0, t = 1.8, d = 0.0)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-1.0, -10.2); C(1.0, -14.0, 4.5, -17.0, 8.5, -17.5); C(7.0, -14.5, 7.2, -11.5, 8.4, -9.0); Z() }, color = 0xFF587892.toInt()),
            RigShape(path = P { M(-22.5, 4.5); C(-20.0, 3.2, -17.5, 2.6, -15.5, 1.4); C(-14.0, -4.5, -8.0, -9.5, 0.0, -10.2); C(8.0, -10.8, 15.0, -6.5, 18.0, 0.0); C(19.0, 2.0, 19.6, 4.0, 20.0, 6.0); L(16.5, 7.5); C(13.0, 4.2, 9.0, 3.6, 5.0, 5.2); C(-2.0, 8.2, -10.0, 8.6, -15.0, 6.6); C(-18.0, 6.8, -20.5, 6.2, -22.5, 4.5); Z() }, color = 0xFF7193ae.toInt(), clip = clip_dol_f),
            RigShape(path = P { M(-22.5, 4.5); C(-17.0, 5.2, -13.0, 4.2, -9.0, 4.6); C(-3.0, 5.6, 5.0, 3.8, 11.0, 3.8); C(7.0, 4.4, 2.0, 7.6, -6.0, 8.0); C(-12.0, 8.2, -18.0, 6.8, -22.5, 4.5); Z() }, color = 0xFFbcd0de.toInt(), clip = clip_dol_f),
            RigShape(path = P { E(-12.2, 0.3, 1.3) }, color = 0xFF241704.toInt()),
        ), motion = null))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-8.5, 6.6); C(-7.5, 10.5, -4.5, 13.8, -0.5, 14.8); C(-1.2, 11.4, -2.2, 8.4, -3.4, 6.4); Z() }, color = 0xFF587892.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = -6.0, y = 6.5, a = 8.0, t = 1.8, d = -0.6)))
        Rig(parts = parts, root = null, shiftY = 0.0)
    }

    val manta: Rig = run {
        val parts = mutableListOf<RigPart>()
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-1.1, 10.2); Q(-0.8, 11.5, -0.6, 12.4); Q(-0.5, 13.3, -0.4, 14.1); Q(-0.3, 14.9, -0.4, 15.5); Q(-0.5, 16.2, -0.7, 16.8); Q(-0.9, 17.4, -1.2, 18.1); Q(-1.4, 18.8, -1.6, 19.7); Q(-1.8, 20.5, -1.9, 21.4); Q(-2.1, 22.2, -2.2, 22.8); L(-2.3, 23.4); Q(-2.1, 24.0, -1.7, 23.6); L(-1.7, 23.6); Q(-1.3, 22.4, -1.0, 21.6); Q(-0.8, 20.8, -0.5, 20.0); Q(-0.2, 19.2, 0.1, 18.5); Q(0.3, 17.9, 0.6, 17.3); Q(0.9, 16.6, 1.1, 15.8); Q(1.3, 15.1, 1.4, 14.1); Q(1.4, 13.1, 1.3, 12.2); Q(1.2, 11.2, 1.1, 10.5); L(1.1, 9.8); Z() }, color = 0xFF22394f.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 0.0, y = 10.0, a = 9.0, t = 2.4, d = -0.8)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(0.0, -9.0); C(3.5, -9.0, 6.0, -8.0, 8.0, -7.0); C(13.0, -8.0, 19.0, -5.5, 23.2, -0.5); C(18.0, 1.0, 12.5, 3.5, 8.0, 7.0); C(5.5, 9.5, 2.5, 11.0, 0.0, 11.5); C(-2.5, 11.0, -5.5, 9.5, -8.0, 7.0); C(-12.5, 3.5, -18.0, 1.0, -23.2, -0.5); C(-19.0, -5.5, -13.0, -8.0, -8.0, -7.0); C(-6.0, -8.0, -3.5, -9.0, 0.0, -9.0); Z() }, color = 0xFF2f4f6a.toInt(), clip = clip_man_l),
        ), motion = RigMotion(kind = RigKind.skew, x = -8.5, y = 0.0, a = 18.0, t = 2.4, d = 0.0)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(0.0, -9.0); C(3.5, -9.0, 6.0, -8.0, 8.0, -7.0); C(13.0, -8.0, 19.0, -5.5, 23.2, -0.5); C(18.0, 1.0, 12.5, 3.5, 8.0, 7.0); C(5.5, 9.5, 2.5, 11.0, 0.0, 11.5); C(-2.5, 11.0, -5.5, 9.5, -8.0, 7.0); C(-12.5, 3.5, -18.0, 1.0, -23.2, -0.5); C(-19.0, -5.5, -13.0, -8.0, -8.0, -7.0); C(-6.0, -8.0, -3.5, -9.0, 0.0, -9.0); Z() }, color = 0xFF2f4f6a.toInt(), clip = clip_man_r),
            RigShape(path = P { M(23.2, -0.5); C(18.0, 1.0, 12.5, 3.5, 8.0, 7.0); C(5.5, 9.5, 2.5, 11.0, 0.0, 11.5); L(0.0, 4.0); C(8.0, 3.0, 16.0, 0.5, 23.2, -0.5); Z() }, color = 0xFF22394f.toInt(), clip = clip_man_r),
        ), motion = RigMotion(kind = RigKind.skew, x = 8.5, y = 0.0, a = -18.0, t = 2.4, d = 0.0)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-6.5, -7.5); C(-8.0, -11.0, -7.5, -14.5, -5.0, -16.0); C(-4.5, -13.0, -4.0, -10.5, -3.0, -8.5); Z(); M(6.5, -7.5); C(8.0, -11.0, 7.5, -14.5, 5.0, -16.0); C(4.5, -13.0, 4.0, -10.5, 3.0, -8.5); Z() }, color = 0xFF2f4f6a.toInt()),
            RigShape(path = P { M(0.0, -9.0); C(3.5, -9.0, 6.0, -8.0, 8.0, -7.0); C(13.0, -8.0, 19.0, -5.5, 23.2, -0.5); C(18.0, 1.0, 12.5, 3.5, 8.0, 7.0); C(5.5, 9.5, 2.5, 11.0, 0.0, 11.5); C(-2.5, 11.0, -5.5, 9.5, -8.0, 7.0); C(-12.5, 3.5, -18.0, 1.0, -23.2, -0.5); C(-19.0, -5.5, -13.0, -8.0, -8.0, -7.0); C(-6.0, -8.0, -3.5, -9.0, 0.0, -9.0); Z() }, color = 0xFF2f4f6a.toInt(), clip = clip_man_c),
            RigShape(path = P { M(23.2, -0.5); C(18.0, 1.0, 12.5, 3.5, 8.0, 7.0); C(5.5, 9.5, 2.5, 11.0, 0.0, 11.5); L(0.0, 4.0); C(8.0, 3.0, 16.0, 0.5, 23.2, -0.5); Z() }, color = 0xFF22394f.toInt(), clip = clip_man_c),
            RigShape(path = P { M(-12.0, -3.4); C(-9.0, -5.8, -5.4, -5.8, -2.6, -3.0); C(-5.4, -1.8, -9.0, -2.0, -12.0, -3.4); Z(); M(12.0, -3.4); C(9.0, -5.8, 5.4, -5.8, 2.6, -3.0); C(5.4, -1.8, 9.0, -2.0, 12.0, -3.4); Z() }, color = 0xFFdfe9f2.toInt()),
        ), motion = null))
        Rig(parts = parts, root = null, shiftY = 0.0)
    }

    val jellyfish: Rig = run {
        val parts = mutableListOf<RigPart>()
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-10.2, 1.6); Q(-10.9, 3.8, -11.3, 5.4); Q(-11.7, 6.9, -11.9, 8.5); Q(-12.1, 10.1, -11.6, 11.4); Q(-11.1, 12.6, -10.3, 13.6); Q(-9.6, 14.5, -9.2, 15.3); Q(-8.8, 16.1, -9.0, 17.0); Q(-9.1, 18.0, -9.5, 19.1); Q(-9.9, 20.2, -10.2, 21.0); L(-10.5, 21.8); Q(-10.3, 22.8, -9.5, 22.2); L(-9.5, 22.2); Q(-8.7, 20.7, -8.2, 19.6); Q(-7.6, 18.4, -7.4, 17.2); Q(-7.2, 15.9, -7.6, 14.8); Q(-8.0, 13.6, -8.7, 12.7); Q(-9.3, 11.7, -9.6, 10.8); Q(-9.9, 9.9, -9.7, 8.7); Q(-9.5, 7.4, -9.0, 6.0); Q(-8.5, 4.5, -8.2, 3.5); L(-7.8, 2.4); Z() }, color = 0xFF8f78d8.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = -9.0, y = 2.0, a = 7.0, t = 1.4, d = 0.0)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-5.7, 1.4); Q(-6.1, 3.3, -6.4, 4.8); Q(-6.7, 6.2, -6.7, 7.7); Q(-6.8, 9.3, -6.1, 10.5); Q(-5.5, 11.7, -4.8, 12.4); Q(-4.0, 13.1, -3.7, 13.6); Q(-3.3, 14.1, -3.4, 15.1); Q(-3.5, 16.2, -3.8, 17.5); Q(-4.2, 18.8, -4.5, 19.8); L(-4.7, 20.7); Q(-4.4, 22.0, -3.3, 21.3); L(-3.3, 21.3); Q(-2.4, 19.4, -1.8, 18.1); Q(-1.3, 16.7, -1.0, 15.3); Q(-0.7, 13.9, -1.1, 12.7); Q(-1.6, 11.5, -2.2, 10.6); Q(-2.8, 9.8, -3.0, 9.3); Q(-3.2, 8.7, -3.0, 7.8); Q(-2.8, 6.9, -2.4, 5.7); Q(-2.0, 4.5, -1.6, 3.6); L(-1.3, 2.6); Z() }, color = 0xFFa996e8.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = -3.5, y = 2.0, a = 7.0, t = 1.4, d = -0.56)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(1.3, 2.6); Q(2.0, 4.5, 2.4, 5.7); Q(2.8, 6.9, 3.0, 7.8); Q(3.2, 8.7, 3.0, 9.3); Q(2.8, 9.9, 2.2, 10.7); Q(1.6, 11.5, 1.2, 12.7); Q(0.7, 13.8, 0.9, 15.1); Q(1.1, 16.4, 1.6, 17.5); Q(2.0, 18.7, 2.4, 19.5); L(2.7, 20.3); Q(3.9, 21.1, 4.3, 19.7); L(4.3, 19.7); Q(3.9, 18.1, 3.6, 17.0); Q(3.3, 15.9, 3.3, 15.1); Q(3.3, 14.2, 3.7, 13.7); Q(4.1, 13.2, 4.8, 12.4); Q(5.5, 11.7, 6.2, 10.5); Q(6.8, 9.3, 6.7, 7.7); Q(6.7, 6.2, 6.4, 4.8); Q(6.1, 3.3, 5.9, 2.3); L(5.7, 1.4); Z() }, color = 0xFFa996e8.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 3.5, y = 2.0, a = 7.0, t = 1.4, d = -1.12)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(7.8, 2.4); Q(8.5, 4.5, 9.0, 6.0); Q(9.5, 7.4, 9.7, 8.7); Q(9.9, 9.9, 9.6, 10.8); Q(9.3, 11.7, 8.7, 12.7); Q(8.0, 13.6, 7.6, 14.8); Q(7.2, 15.9, 7.4, 17.2); Q(7.6, 18.4, 8.2, 19.6); Q(8.7, 20.7, 9.1, 21.5); L(9.5, 22.2); Q(10.3, 22.8, 10.5, 21.8); L(10.5, 21.8); Q(9.9, 20.2, 9.5, 19.1); Q(9.1, 18.0, 9.0, 17.0); Q(8.8, 16.1, 9.2, 15.3); Q(9.6, 14.5, 10.3, 13.6); Q(11.1, 12.6, 11.6, 11.4); Q(12.1, 10.1, 11.9, 8.5); Q(11.7, 6.9, 11.3, 5.4); Q(10.9, 3.8, 10.6, 2.7); L(10.2, 1.6); Z() }, color = 0xFF8f78d8.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 9.0, y = 2.0, a = 7.0, t = 1.4, d = -1.68)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-15.0, 2.5); C(-15.5, -9.0, -8.0, -16.5, 0.0, -16.5); C(8.0, -16.5, 15.5, -9.0, 15.0, 2.5); Q(11.25, 6.5, 7.5, 3.0); Q(3.75, 6.5, 0.0, 3.0); Q(-3.75, 6.5, -7.5, 3.0); Q(-11.25, 6.5, -15.0, 2.5); Z() }, color = 0xFFb9a6ee.toInt()),
        ), motion = RigMotion(kind = RigKind.bell, x = 0.0, y = -4.0, a = 0.0, t = 2.8, d = 0.0)))
        Rig(parts = parts, root = null, shiftY = -2.5)
    }

    val moonjelly: Rig = run {
        val parts = mutableListOf<RigPart>()
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-9.0, 1.1); Q(-9.6, 2.8, -10.0, 4.1); Q(-10.4, 5.3, -10.6, 6.8); Q(-10.7, 8.2, -10.1, 9.4); Q(-9.5, 10.6, -8.7, 11.3); Q(-7.9, 12.1, -7.6, 12.6); Q(-7.2, 13.1, -7.4, 13.9); Q(-7.5, 14.8, -8.0, 15.9); Q(-8.5, 17.0, -8.8, 17.8); L(-9.2, 18.6); Q(-9.0, 19.9, -7.8, 19.4); L(-7.8, 19.4); Q(-6.8, 17.8, -6.2, 16.7); Q(-5.5, 15.5, -5.1, 14.2); Q(-4.8, 12.9, -5.2, 11.7); Q(-5.6, 10.5, -6.2, 9.7); Q(-6.9, 8.8, -7.1, 8.3); Q(-7.3, 7.8, -7.1, 7.1); Q(-6.8, 6.4, -6.3, 5.4); Q(-5.8, 4.4, -5.4, 3.6); L(-5.0, 2.9); Z() }, color = 0xFF93a6e2.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = -7.0, y = 2.0, a = 7.0, t = 1.4, d = 0.0)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-4.6, 2.5); Q(-4.0, 4.3, -3.7, 5.5); Q(-3.4, 6.7, -3.2, 7.7); Q(-3.1, 8.7, -3.3, 9.4); Q(-3.5, 10.2, -4.1, 11.1); Q(-4.6, 12.0, -4.9, 13.2); Q(-5.2, 14.4, -4.9, 15.8); Q(-4.6, 17.2, -4.1, 18.6); Q(-3.5, 19.9, -3.1, 20.8); L(-2.7, 21.8); Q(-1.6, 22.5, -1.3, 21.2); L(-1.3, 21.2); Q(-1.8, 19.3, -2.2, 18.0); Q(-2.6, 16.7, -2.7, 15.6); Q(-2.8, 14.6, -2.4, 13.9); Q(-2.1, 13.2, -1.4, 12.4); Q(-0.8, 11.6, -0.3, 10.4); Q(0.3, 9.3, 0.3, 7.8); Q(0.4, 6.3, 0.2, 4.9); Q(0.0, 3.5, -0.1, 2.5); L(-0.2, 1.5); Z() }, color = 0xFF93a6e2.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = -2.4, y = 2.0, a = 7.0, t = 1.4, d = -0.56)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(0.3, 2.6); Q(1.0, 4.4, 1.4, 5.7); Q(1.9, 6.9, 2.1, 7.9); Q(2.3, 8.8, 2.1, 9.5); Q(1.9, 10.2, 1.4, 11.1); Q(0.9, 12.0, 0.5, 13.2); Q(0.2, 14.4, 0.4, 15.6); Q(0.6, 16.9, 1.1, 18.1); Q(1.6, 19.2, 1.9, 20.0); L(2.3, 20.8); Q(3.4, 21.5, 3.7, 20.2); L(3.7, 20.2); Q(3.3, 18.6, 3.0, 17.5); Q(2.7, 16.4, 2.7, 15.5); Q(2.6, 14.6, 3.0, 14.0); Q(3.3, 13.3, 4.0, 12.5); Q(4.7, 11.6, 5.2, 10.4); Q(5.7, 9.2, 5.6, 7.7); Q(5.6, 6.1, 5.2, 4.7); Q(4.9, 3.3, 4.7, 2.3); L(4.5, 1.4); Z() }, color = 0xFF93a6e2.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 2.4, y = 2.0, a = 7.0, t = 1.4, d = -1.12)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(5.0, 2.9); Q(5.8, 4.4, 6.3, 5.4); Q(6.8, 6.4, 7.0, 7.1); Q(7.3, 7.9, 7.1, 8.4); Q(7.0, 8.9, 6.5, 9.8); Q(5.9, 10.6, 5.6, 11.8); Q(5.3, 12.9, 5.6, 14.2); Q(5.9, 15.5, 6.4, 16.6); Q(7.0, 17.8, 7.4, 18.5); L(7.8, 19.3); Q(8.9, 20.0, 9.2, 18.7); L(9.2, 18.7); Q(8.7, 17.1, 8.3, 16.0); Q(7.9, 14.8, 7.8, 14.0); Q(7.7, 13.1, 8.1, 12.5); Q(8.4, 12.0, 9.0, 11.2); Q(9.7, 10.5, 10.2, 9.3); Q(10.7, 8.1, 10.6, 6.7); Q(10.4, 5.3, 10.0, 4.1); Q(9.6, 2.8, 9.3, 2.0); L(9.0, 1.1); Z() }, color = 0xFF93a6e2.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 7.0, y = 2.0, a = 7.0, t = 1.4, d = -1.68)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-18.5, 1.0); C(-18.5, -9.5, -10.0, -15.5, 0.0, -15.5); C(10.0, -15.5, 18.5, -9.5, 18.5, 1.0); Q(15.4, 4.6, 12.3, 1.5); Q(9.2, 4.8, 6.2, 1.6); Q(3.1, 5.0, 0.0, 1.7); Q(-3.1, 5.0, -6.2, 1.6); Q(-9.2, 4.8, -12.3, 1.5); Q(-15.4, 4.6, -18.5, 1.0); Z() }, color = 0xFFc3d1f3.toInt()),
            RigShape(path = P { E(0.0, -11.0, 2.5) }, color = 0xFFa58fe0.toInt()),
            RigShape(path = P { E(-4.4, -6.6, 2.5) }, color = 0xFFa58fe0.toInt()),
            RigShape(path = P { E(4.4, -6.6, 2.5) }, color = 0xFFa58fe0.toInt()),
            RigShape(path = P { E(0.0, -2.2, 2.5) }, color = 0xFFa58fe0.toInt()),
        ), motion = RigMotion(kind = RigKind.bell, x = 0.0, y = -4.0, a = 0.0, t = 2.8, d = 0.0)))
        Rig(parts = parts, root = null, shiftY = -2.5)
    }

    val cuttlefish: Rig = run {
        val parts = mutableListOf<RigPart>()
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-5.0, -5.0); C(-2.0, -12.0, 3.0, -9.5, 6.0, -11.5); C(9.0, -13.5, 12.0, -10.0, 15.0, -11.0); C(18.0, -12.0, 21.0, -8.0, 22.5, -4.5); C(23.5, -2.0, 23.5, 2.0, 22.5, 4.5); C(21.0, 8.0, 18.0, 12.0, 15.0, 11.0); C(12.0, 10.0, 9.0, 13.5, 6.0, 11.5); C(3.0, 9.5, -2.0, 12.0, -5.0, 5.0); Z() }, color = 0xFFb57a4c.toInt()),
        ), motion = RigMotion(kind = RigKind.skirt, x = 8.0, y = 0.0, a = 0.0, t = 0.6, d = 0.0)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-12.2, -4.7); Q(-14.8, -4.8, -16.4, -4.9); Q(-18.0, -4.9, -19.4, -4.6); Q(-20.8, -4.3, -21.7, -4.0); L(-22.7, -3.6); Q(-23.4, -2.9, -22.5, -2.6); L(-22.5, -2.6); Q(-20.5, -2.7, -19.3, -2.7); Q(-18.0, -2.7, -16.6, -2.4); Q(-15.2, -2.0, -14.0, -1.7); L(-12.8, -1.3); Z() }, color = 0xFFd9a273.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = -12.5, y = -3.0, a = 6.0, t = 1.4, d = 0.0)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-12.6, -2.7); Q(-15.1, -2.3, -16.6, -2.0); Q(-18.2, -1.7, -19.6, -1.1); Q(-20.9, -0.5, -21.9, 0.0); L(-22.8, 0.6); Q(-23.3, 1.4, -22.4, 1.6); L(-22.4, 1.6); Q(-20.4, 1.1, -19.1, 0.8); Q(-17.8, 0.5, -16.3, 0.5); Q(-14.9, 0.5, -13.6, 0.6); L(-12.4, 0.7); Z() }, color = 0xFFd9a273.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = -12.5, y = -1.0, a = 6.0, t = 1.4, d = -0.35)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-12.9, -0.6); Q(-15.4, 0.3, -16.9, 0.9); Q(-18.4, 1.6, -19.8, 2.4); Q(-21.1, 3.3, -22.0, 4.1); L(-22.9, 4.8); Q(-23.2, 5.7, -22.3, 5.8); L(-22.3, 5.8); Q(-20.2, 4.8, -18.9, 4.2); Q(-17.6, 3.6, -16.1, 3.3); Q(-14.6, 3.0, -13.3, 2.8); L(-12.1, 2.6); Z() }, color = 0xFFd9a273.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = -12.5, y = 1.0, a = 6.0, t = 1.4, d = -0.7)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-13.2, 1.5); Q(-15.6, 2.9, -17.1, 3.9); Q(-18.6, 4.9, -19.9, 6.0); Q(-21.2, 7.2, -22.1, 8.1); L(-23.0, 9.1); Q(-23.2, 10.0, -22.2, 9.9); L(-22.2, 9.9); Q(-20.1, 8.5, -18.8, 7.6); Q(-17.4, 6.7, -15.9, 6.1); Q(-14.3, 5.4, -13.0, 5.0); L(-11.8, 4.5); Z() }, color = 0xFFd9a273.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = -12.5, y = 3.0, a = 6.0, t = 1.4, d = -1.05)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-15.9, 0.0); C(-15.9, -2.14, -14.68, -4.12, -12.7, -5.2); C(-10.72, -6.27, -8.28, -6.27, -6.3, -5.2); C(-4.32, -4.12, -3.1, -2.14, -3.1, 0.0); C(-3.1, 2.14, -4.32, 4.12, -6.3, 5.2); C(-8.28, 6.27, -10.72, 6.27, -12.7, 5.2); C(-14.68, 4.12, -15.9, 2.14, -15.9, 0.0); Z(); M(-6.0, 0.0); C(-6.0, -6.0, 1.0, -9.0, 8.0, -9.0); C(16.0, -9.0, 21.5, -5.0, 21.5, 0.0); C(21.5, 5.0, 16.0, 9.0, 8.0, 9.0); C(1.0, 9.0, -6.0, 6.0, -6.0, 0.0); Z() }, color = 0xFFd9a273.toInt()),
            RigShape(path = P { M(8.0, -9.0); C(16.0, -9.0, 21.5, -5.0, 21.5, 0.0); C(21.5, 5.0, 16.0, 9.0, 8.0, 9.0); C(13.0, 6.0, 14.5, 3.0, 14.5, 0.0); C(14.5, -3.0, 13.0, -6.0, 8.0, -9.0); Z() }, color = 0xFFc48d5e.toInt()),
            RigShape(path = P { E(-9.8, -0.6, 1.7) }, color = 0xFF241704.toInt()),
        ), motion = null))
        Rig(parts = parts, root = null, shiftY = 0.0)
    }

    val whale: Rig = run {
        val parts = mutableListOf<RigPart>()
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(19.5, -4.6); C(17.0, -8.0, 14.0, -11.6, 11.6, -12.6); C(15.0, -14.6, 18.6, -13.6, 20.4, -10.6); C(21.0, -13.0, 22.2, -15.4, 23.6, -16.6); C(24.0, -12.6, 23.0, -8.0, 21.6, -4.4); Z() }, color = 0xFF2f5a80.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = 20.4, y = -5.0, a = 10.0, t = 4.0, d = 0.0)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-23.0, 1.5); C(-22.5, -4.0, -16.0, -7.6, -8.0, -8.0); C(1.0, -8.5, 9.0, -6.0, 14.0, -2.5); C(16.5, -0.8, 18.0, -3.0, 19.0, -6.0); L(21.5, -5.0); C(21.0, 0.0, 16.0, 5.0, 8.0, 7.0); C(-1.0, 9.4, -14.0, 10.0, -20.0, 7.0); C(-22.5, 5.6, -23.0, 3.6, -23.0, 1.5); Z() }, color = 0xFF3f73a0.toInt()),
            RigShape(path = P { M(-22.8, 2.8); C(-17.0, 5.2, -11.5, 4.2, -7.6, 1.4); C(-4.0, 4.0, 2.0, 5.0, 8.0, 6.8); C(-1.0, 9.2, -14.0, 9.8, -20.0, 7.0); C(-21.8, 6.0, -22.6, 4.4, -22.8, 2.8); Z() }, color = 0xFFa9cbe2.toInt()),
        ), motion = null))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { M(-5.0, 5.6); C(-3.4, 9.6, 0.0, 12.8, 4.4, 13.6); C(3.0, 10.4, 1.6, 7.6, 0.2, 5.4); Z() }, color = 0xFF2f5a80.toInt()),
        ), motion = RigMotion(kind = RigKind.swing, x = -2.5, y = 5.6, a = 6.0, t = 4.0, d = -1.2)))
        parts.add(RigPart(shapes = listOf(
            RigShape(path = P { E(-9.4, -0.4, 1.3) }, color = 0xFF0b1a24.toInt()),
        ), motion = null))
        Rig(parts = parts, root = null, shiftY = 0.0)
    }

    /// By piece image name ("piece-<name>").
    val byName: Map<String, Rig> = mapOf("clownfish" to clownfish, "parrotfish" to parrotfish, "lanternfish" to lanternfish, "butterflyfish" to butterflyfish, "turtle" to turtle, "dolphin" to dolphin, "manta" to manta, "jellyfish" to jellyfish, "moonjelly" to moonjelly, "cuttlefish" to cuttlefish, "whale" to whale)
}
