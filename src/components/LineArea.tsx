import { Canvas, LinearGradient, Path, Skia, vec } from '@shopify/react-native-skia';
import { useMemo } from 'react';
import { ocean } from '../theme/ocean';

type Props = {
  data: number[];
  width: number;
  height: number;
  color?: string;
  strokeWidth?: number;
};

// A small line + soft area fill. Used both as an inline sparkline and as the
// larger trend chart. Static (no animation): cheap, renders once per data change.
export function LineArea({ data, width, height, color = ocean.crest, strokeWidth = 2 }: Props) {
  const { line, area } = useMemo(() => {
    const padY = strokeWidth + 2;
    const n = data.length;
    if (n < 2) return { line: null, area: null };
    const max = Math.max(...data, 1);
    const min = Math.min(...data, 0);
    const span = max - min || 1;
    const x = (i: number) => (i / (n - 1)) * width;
    const y = (v: number) => padY + (1 - (v - min) / span) * (height - padY * 2);

    const l = Skia.PathBuilder.Make();
    l.moveTo(0, y(data[0]));
    for (let i = 1; i < n; i++) l.lineTo(x(i), y(data[i]));

    const a = Skia.PathBuilder.Make();
    a.moveTo(0, y(data[0]));
    for (let i = 1; i < n; i++) a.lineTo(x(i), y(data[i]));
    a.lineTo(width, height);
    a.lineTo(0, height);
    a.close();

    return { line: l.detach(), area: a.detach() };
  }, [data, width, height, strokeWidth]);

  if (!line || !area) return null;

  return (
    <Canvas style={{ width, height }}>
      <Path path={area}>
        <LinearGradient
          start={vec(0, 0)}
          end={vec(0, height)}
          colors={[`${color}44`, `${color}00`]}
        />
      </Path>
      <Path path={line} style="stroke" strokeWidth={strokeWidth} strokeJoin="round" strokeCap="round" color={color} />
    </Canvas>
  );
}
