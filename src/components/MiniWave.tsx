import { Canvas, Circle, Group, LinearGradient, Path, Skia, vec } from '@shopify/react-native-skia';
import { useEffect, useMemo } from 'react';
import {
  cancelAnimation,
  Easing,
  useDerivedValue,
  useSharedValue,
  withRepeat,
  withTiming,
  type SharedValue,
} from 'react-native-reanimated';
import { useWaveStore } from '../store/useWaveStore';
import { themeById } from '../theme/cosmetics';

// A small, self-contained animated sea for the hero, in the active theme. The
// faint twinkling lights on the horizon are ambient decoration (a seascape at
// night); when the community backend lands they can be tied to real presence.
export function MiniWave({
  width,
  height,
  lights = 0,
}: {
  width: number;
  height: number;
  lights?: number;
}) {
  const theme = themeById(useWaveStore((s) => s.activeThemeId));
  const clock = useSharedValue(0);

  useEffect(() => {
    clock.value = withRepeat(
      withTiming(Math.PI * 2, { duration: 6000, easing: Easing.linear }),
      -1,
      false,
    );
    return () => cancelAnimation(clock);
  }, [clock]);

  const path = useDerivedValue(() => {
    const p = Skia.PathBuilder.Make();
    const baseY = height * 0.52;
    const amp = height * 0.11;
    const steps = 40;
    p.moveTo(0, baseY);
    for (let i = 0; i <= steps; i++) {
      const fx = i / steps;
      const x = fx * width;
      const t = fx * Math.PI * 3;
      const y =
        baseY + Math.sin(t + clock.value) * amp + Math.sin(t * 0.5 - clock.value * 0.7) * amp * 0.4;
      p.lineTo(x, y);
    }
    p.lineTo(width, height);
    p.lineTo(0, height);
    p.close();
    return p.detach();
  });

  const dots = useMemo(
    () =>
      Array.from({ length: lights }, (_, i) => ({
        x: width * 0.06 + ((i + 0.5) / lights) * width * 0.88,
        y: height * (0.24 + (i % 3) * 0.05),
        r: 1.4 + (i % 2),
        phase: i * 1.3,
      })),
    [lights, width, height],
  );

  return (
    <Canvas style={{ width, height }} pointerEvents="none">
      {dots.map((d, i) => (
        <HorizonLight key={i} cx={d.x} cy={d.y} r={d.r} phase={d.phase} clock={clock} />
      ))}
      <Path path={path}>
        <LinearGradient
          start={vec(0, height * 0.3)}
          end={vec(0, height)}
          colors={[theme.waveTop, theme.waveBottom]}
        />
      </Path>
    </Canvas>
  );
}

function HorizonLight({
  cx,
  cy,
  r,
  phase,
  clock,
}: {
  cx: number;
  cy: number;
  r: number;
  phase: number;
  clock: SharedValue<number>;
}) {
  const opacity = useDerivedValue(
    () => 0.2 + 0.35 * (0.5 + 0.5 * Math.sin(clock.value * 3 + phase)),
  );
  return (
    <Group opacity={opacity}>
      <Circle cx={cx} cy={cy} r={r} color="#eaf4fb" />
    </Group>
  );
}
