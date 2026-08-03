import {
  Canvas,
  Group,
  LinearGradient,
  Path,
  Skia,
  vec,
} from '@shopify/react-native-skia';
import { useEffect } from 'react';
import { StyleSheet, useWindowDimensions } from 'react-native';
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

type Props = {
  // 0 at session start, 1 at the end. Drives the water receding.
  progress: SharedValue<number>;
};

// Builds one wavy top edge closed down to the bottom of the screen.
// `lift` raises/lowers the resting water line; `phase`/`amp` shape the surface.
function buildWave(
  width: number,
  height: number,
  levelFrac: number,
  clock: number,
  amp: number,
  freq: number,
  phaseShift: number,
) {
  'worklet';
  const p = Skia.PathBuilder.Make();
  const levelY = height * (1 - levelFrac);
  const steps = 48;
  p.moveTo(0, height);
  p.lineTo(0, levelY);
  for (let i = 0; i <= steps; i++) {
    const x = (i / steps) * width;
    const t = (i / steps) * Math.PI * freq;
    const y =
      levelY +
      Math.sin(t + clock + phaseShift) * amp +
      Math.sin(t * 0.5 - clock * 0.7 + phaseShift) * amp * 0.45;
    p.lineTo(x, y);
  }
  p.lineTo(width, height);
  p.close();
  return p.detach();
}

export function Wave({ progress }: Props) {
  const { width, height } = useWindowDimensions();
  const clock = useSharedValue(0);
  const theme = themeById(useWaveStore((s) => s.activeThemeId));

  useEffect(() => {
    clock.value = withRepeat(
      withTiming(Math.PI * 2, { duration: 7000, easing: Easing.linear }),
      -1,
      false,
    );
    return () => cancelAnimation(clock);
  }, [clock]);

  // Water line: a gentle early rise (the urge cresting), then a long recede.
  const level = useDerivedValue(() => {
    const rise = Math.sin(progress.value * Math.PI) * 0.07;
    return 0.26 + 0.5 * (1 - progress.value) + rise;
  });

  // Surface calms as the urge passes.
  const amp = useDerivedValue(() => 26 - 14 * progress.value);

  const backPath = useDerivedValue(() =>
    buildWave(width, height, level.value + 0.06, clock.value * 0.8, amp.value * 0.7, 5, 1.6),
  );
  const frontPath = useDerivedValue(() =>
    buildWave(width, height, level.value, clock.value, amp.value, 3.5, 0),
  );

  return (
    <Canvas style={StyleSheet.absoluteFill} pointerEvents="none">
      <Group>
        <Path path={backPath} opacity={0.5}>
          <LinearGradient
            start={vec(0, height * 0.2)}
            end={vec(0, height)}
            colors={[theme.crest, theme.waveBottom]}
          />
        </Path>
        <Path path={frontPath}>
          <LinearGradient
            start={vec(0, height * 0.25)}
            end={vec(0, height)}
            colors={[theme.waveTop, theme.waveBottom]}
          />
        </Path>
      </Group>
    </Canvas>
  );
}
