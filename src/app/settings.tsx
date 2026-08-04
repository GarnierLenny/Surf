import { useRouter } from 'expo-router';
import Constants from 'expo-constants';
import * as Haptics from 'expo-haptics';
import { ChevronLeft, ChevronRight, Heart, Lock, RotateCcw } from 'lucide-react-native';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useWaveStore } from '../store/useWaveStore';
import { ocean } from '../theme/ocean';

function Row({
  icon,
  title,
  sub,
  onPress,
}: {
  icon: React.ReactNode;
  title: string;
  sub: string;
  onPress: () => void;
}) {
  return (
    <Pressable style={styles.row} onPress={onPress}>
      <View style={styles.rowIcon}>{icon}</View>
      <View style={{ flex: 1 }}>
        <Text style={styles.rowTitle}>{title}</Text>
        <Text style={styles.rowSub}>{sub}</Text>
      </View>
      <ChevronRight color={ocean.textFaint} size={20} strokeWidth={2.2} />
    </Pressable>
  );
}

export default function SettingsScreen() {
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const setOnboarded = useWaveStore((s) => s.setOnboarded);

  const replay = () => {
    Haptics.selectionAsync();
    setOnboarded(false);
    router.back();
  };

  return (
    <ScrollView
      style={styles.root}
      contentContainerStyle={[
        styles.content,
        { paddingTop: insets.top + 24, paddingBottom: insets.bottom + 40 },
      ]}
    >
      <Pressable onPress={() => router.back()} hitSlop={12} style={styles.backRow}>
        <ChevronLeft color={ocean.textDim} size={18} strokeWidth={2.2} />
        <Text style={styles.back}>Back</Text>
      </Pressable>

      <Text style={styles.h1}>Settings</Text>

      <View style={styles.list}>
        <Row
          icon={<RotateCcw color={ocean.crest} size={20} strokeWidth={2.2} />}
          title="Replay the intro"
          sub="Take the dive through the science again."
          onPress={replay}
        />
        <Row
          icon={<Heart color={ocean.crest} size={20} strokeWidth={2.2} />}
          title="Support Surf"
          sub="Free forever. Leave a tip if it helped."
          onPress={() => router.push('/support')}
        />
      </View>

      <View style={styles.note}>
        <Lock color={ocean.textFaint} size={15} strokeWidth={2.2} />
        <Text style={styles.noteText}>
          Nothing you enter ever leaves your phone. No account, no cloud, no tracking. When your
          device asks for reduced motion, Surf listens.
        </Text>
      </View>

      <Text style={styles.version}>Surf v{Constants.expoConfig?.version ?? '1.0.0'}</Text>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: ocean.bg },
  content: { paddingHorizontal: 28 },
  backRow: { flexDirection: 'row', alignItems: 'center', gap: 2, marginBottom: 20 },
  back: { color: ocean.textDim, fontSize: 16, fontWeight: '600' },
  h1: { color: ocean.text, fontSize: 36, fontWeight: '800', letterSpacing: -0.5 },
  list: { marginTop: 28, gap: 12 },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 16,
    padding: 18,
    borderRadius: 18,
    borderWidth: 1,
    borderColor: ocean.surfaceLine,
    backgroundColor: ocean.surface,
  },
  rowIcon: { width: 24, alignItems: 'center' },
  rowTitle: { color: ocean.text, fontSize: 17, fontWeight: '700' },
  rowSub: { color: ocean.textDim, fontSize: 13, fontWeight: '500', marginTop: 3 },
  note: { flexDirection: 'row', gap: 10, marginTop: 30, paddingHorizontal: 4 },
  noteText: { flex: 1, color: ocean.textFaint, fontSize: 13, lineHeight: 20, fontWeight: '500' },
  version: { color: ocean.textFaint, fontSize: 12, fontWeight: '600', textAlign: 'center', marginTop: 30 },
});
