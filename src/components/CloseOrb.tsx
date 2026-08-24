import { X } from 'lucide-react-native';
import { Pressable, StyleSheet, type StyleProp, type ViewStyle } from 'react-native';
import { ocean } from '../theme/ocean';

// The floating close button every layer shares: a small dark glass orb, so the
// X stays readable over the sun, the bright sky, and the deep alike.
export function CloseOrb({
  onPress,
  style,
}: {
  onPress: () => void;
  style?: StyleProp<ViewStyle>;
}) {
  return (
    <Pressable onPress={onPress} hitSlop={10} style={[styles.orb, style]}>
      <X color={ocean.text} size={22} strokeWidth={2.2} />
    </Pressable>
  );
}

const styles = StyleSheet.create({
  orb: {
    width: 40,
    height: 40,
    borderRadius: 20,
    backgroundColor: 'rgba(6,22,32,0.45)',
    borderWidth: 1,
    borderColor: 'rgba(234,244,251,0.14)',
    alignItems: 'center',
    justifyContent: 'center',
  },
});
