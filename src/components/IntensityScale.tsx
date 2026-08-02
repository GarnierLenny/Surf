import * as Haptics from 'expo-haptics';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { ocean } from '../theme/ocean';

type Props = {
  value: number | null;
  onChange: (v: number) => void;
};

// A 0..10 tap scale. Coral fills up to the chosen level — the urge, made visible.
export function IntensityScale({ value, onChange }: Props) {
  return (
    <View style={styles.wrap}>
      <View style={styles.row}>
        {Array.from({ length: 11 }, (_, i) => {
          const active = value !== null && i <= value;
          const selected = value === i;
          return (
            <Pressable
              key={i}
              hitSlop={6}
              onPress={() => {
                Haptics.selectionAsync();
                onChange(i);
              }}
              style={[
                styles.dot,
                active && styles.dotActive,
                selected && styles.dotSelected,
              ]}
            >
              <Text style={[styles.num, active && styles.numActive]}>{i}</Text>
            </Pressable>
          );
        })}
      </View>
      <View style={styles.labels}>
        <Text style={styles.label}>barely there</Text>
        <Text style={styles.label}>overwhelming</Text>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { width: '100%', gap: 14 },
  row: { flexDirection: 'row', justifyContent: 'space-between', gap: 6 },
  dot: {
    flex: 1,
    aspectRatio: 1,
    borderRadius: 999,
    borderWidth: 1.5,
    borderColor: ocean.surfaceLine,
    alignItems: 'center',
    justifyContent: 'center',
  },
  dotActive: { backgroundColor: ocean.urgeSoft, borderColor: ocean.urge },
  dotSelected: { backgroundColor: ocean.urge, borderColor: ocean.urge },
  num: { color: ocean.textFaint, fontSize: 13, fontWeight: '700' },
  numActive: { color: ocean.text },
  labels: { flexDirection: 'row', justifyContent: 'space-between' },
  label: { color: ocean.textFaint, fontSize: 12, fontWeight: '600' },
});
