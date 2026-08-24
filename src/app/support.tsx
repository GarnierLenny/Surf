import { useRouter } from 'expo-router';
import * as Haptics from 'expo-haptics';
import { Check, ChevronLeft, Heart } from 'lucide-react-native';
import { useEffect, useState } from 'react';
import { ActivityIndicator, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import type { PurchasesPackage } from 'react-native-purchases';
import { fetchPlusPackage, purchasePlus, restorePlus } from '../lib/purchases';
import { useWaveStore } from '../store/useWaveStore';
import { ocean } from '../theme/ocean';

// What unlocking Deep gives. All cosmetic or convenience: never the help itself.
const PERKS = [
  'Weather for your sea: rain, night, and more',
  'Every wave theme',
  'Extra ambient soundscapes',
  'Deeper journal insights',
];

type Status =
  | { kind: 'loading' }
  | { kind: 'ready'; pkg: PurchasesPackage }
  | { kind: 'unavailable' };

export default function Support() {
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const isSupporter = useWaveStore((s) => s.isSupporter);

  const [status, setStatus] = useState<Status>({ kind: 'loading' });
  const [busy, setBusy] = useState(false);
  const [restoring, setRestoring] = useState(false);
  const [message, setMessage] = useState<string | null>(null);

  useEffect(() => {
    let alive = true;
    fetchPlusPackage().then((pkg) => {
      if (!alive) return;
      setStatus(pkg ? { kind: 'ready', pkg } : { kind: 'unavailable' });
    });
    return () => {
      alive = false;
    };
  }, []);

  const unlock = async (pkg: PurchasesPackage) => {
    if (busy) return;
    setMessage(null);
    setBusy(true);
    const result = await purchasePlus(pkg);
    setBusy(false);
    if (result === 'success') {
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
    } else if (result === 'error') {
      setMessage('Something went wrong. You have not been charged.');
    }
    // 'cancelled' is silent.
  };

  const restore = async () => {
    if (restoring) return;
    setRestoring(true);
    const found = await restorePlus();
    setRestoring(false);
    setMessage(found ? 'Restored. Welcome back.' : 'Nothing to restore yet.');
  };

  // Already unlocked: a calm thank-you, no selling.
  if (isSupporter) {
    return (
      <ScrollView
        style={styles.root}
        contentContainerStyle={[styles.content, { paddingTop: insets.top + 24, paddingBottom: insets.bottom + 40 }]}
      >
        <Pressable onPress={() => router.back()} hitSlop={12} style={styles.backRow}>
          <ChevronLeft color={ocean.textDim} size={18} strokeWidth={2.2} />
          <Text style={styles.back}>Back</Text>
        </Pressable>
        <View style={styles.badge}>
          <Heart color={ocean.crest} size={16} strokeWidth={2.4} fill={ocean.crest} />
          <Text style={styles.badgeText}>You have Surf Deep</Text>
        </View>
        <Text style={styles.h1}>Thank you.</Text>
        <Text style={styles.lede}>
          You helped keep Surf free for everyone. Every extra is unlocked, just for the joy of it.
        </Text>
        <Pressable style={styles.primary} onPress={() => router.back()}>
          <Text style={styles.primaryText}>Back to the sea</Text>
        </Pressable>
      </ScrollView>
    );
  }

  return (
    <ScrollView
      style={styles.root}
      contentContainerStyle={[styles.content, { paddingTop: insets.top + 24, paddingBottom: insets.bottom + 40 }]}
    >
      <Pressable onPress={() => router.back()} hitSlop={12} style={styles.backRow}>
        <ChevronLeft color={ocean.textDim} size={18} strokeWidth={2.2} />
        <Text style={styles.back}>Back</Text>
      </Pressable>

      <Text style={styles.h1}>Surf Deep</Text>
      <Text style={styles.lede}>
        The whole app, and all the help, is free forever. Deep is a one-time, optional unlock for
        the extras, just if you love Surf and want to support it.
      </Text>

      <View style={styles.perks}>
        {PERKS.map((p) => (
          <View key={p} style={styles.perk}>
            <Check color={ocean.crest} size={18} strokeWidth={2.6} />
            <Text style={styles.perkText}>{p}</Text>
          </View>
        ))}
      </View>

      {status.kind === 'loading' && (
        <View style={styles.center}>
          <ActivityIndicator color={ocean.crest} />
        </View>
      )}

      {status.kind === 'unavailable' && (
        <Text style={styles.note}>Deep is not available right now. Please check back soon.</Text>
      )}

      {status.kind === 'ready' && (
        <Pressable style={styles.primary} onPress={() => unlock(status.pkg)} disabled={busy}>
          {busy ? (
            <ActivityIndicator color={ocean.bgDeep} />
          ) : (
            <Text style={styles.primaryText}>Unlock Deep · {status.pkg.product.priceString}</Text>
          )}
        </Pressable>
      )}

      {message && <Text style={styles.message}>{message}</Text>}

      <Pressable onPress={restore} hitSlop={10} style={styles.restore}>
        <Text style={styles.restoreText}>{restoring ? 'Restoring…' : 'Restore purchase'}</Text>
      </Pressable>

      <Text style={styles.fineprint}>One-time purchase. No subscription. Surf works the same without it.</Text>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: ocean.bg },
  content: { paddingHorizontal: 28 },
  back: { color: ocean.textDim, fontSize: 16, fontWeight: '600' },
  backRow: { flexDirection: 'row', alignItems: 'center', gap: 2, marginBottom: 20 },
  h1: { color: ocean.text, fontSize: 36, fontWeight: '800', letterSpacing: -0.5 },
  lede: { color: ocean.textDim, fontSize: 18, lineHeight: 27, marginTop: 14 },
  perks: { marginTop: 30, gap: 14 },
  perk: { flexDirection: 'row', alignItems: 'center', gap: 12 },
  perkText: { color: ocean.text, fontSize: 17, fontWeight: '600' },
  center: { paddingVertical: 34, alignItems: 'center' },
  note: { color: ocean.textFaint, fontSize: 15, fontWeight: '600', marginTop: 32, lineHeight: 22 },
  primary: {
    marginTop: 34,
    backgroundColor: ocean.crest,
    borderRadius: 16,
    paddingVertical: 18,
    alignItems: 'center',
  },
  primaryText: { color: ocean.bgDeep, fontSize: 17, fontWeight: '800' },
  message: { color: ocean.textDim, fontSize: 14, fontWeight: '600', marginTop: 20, textAlign: 'center' },
  badge: {
    flexDirection: 'row',
    alignItems: 'center',
    alignSelf: 'flex-start',
    gap: 7,
    marginBottom: 18,
    paddingVertical: 7,
    paddingHorizontal: 12,
    borderRadius: 999,
    backgroundColor: ocean.surface,
    borderWidth: 1,
    borderColor: ocean.surfaceLine,
  },
  badgeText: { color: ocean.crest, fontSize: 13, fontWeight: '700' },
  restore: { marginTop: 24, alignItems: 'center' },
  restoreText: { color: ocean.textFaint, fontSize: 14, fontWeight: '600' },
  fineprint: { color: ocean.textFaint, fontSize: 12, fontWeight: '500', marginTop: 22, textAlign: 'center', lineHeight: 18 },
});
