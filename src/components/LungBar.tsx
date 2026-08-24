import { StyleSheet, View } from 'react-native';
import Animated, { useAnimatedStyle, type SharedValue } from 'react-native-reanimated';
import { ocean } from '../theme/ocean';

// The breath pacer: a rounded pill whose fill rises on the inhale and drains on
// the exhale. Shared by the ride (driven by the real breath cycle) and the
// Settings pace picker (driven by a preview loop), so both always look alike.

// Inner height (px); the fill is this * breath fraction.
export const LUNG_FILL_H = 166;

export function LungBar({ fill }: { fill: SharedValue<number> }) {
  const fillStyle = useAnimatedStyle(() => ({
    height: fill.value * LUNG_FILL_H,
    opacity: 0.8 + fill.value * 0.2,
  }));
  return (
    <View style={styles.lung}>
      <Animated.View style={[styles.lungFill, fillStyle]} />
    </View>
  );
}

const styles = StyleSheet.create({
  lung: {
    width: 52,
    height: 182,
    borderRadius: 26,
    borderWidth: 2,
    borderColor: ocean.crest,
    padding: 6,
    justifyContent: 'flex-end',
    overflow: 'hidden',
  },
  lungFill: {
    width: '100%',
    borderRadius: 20,
    backgroundColor: ocean.crest,
  },
});
