export type ComponentInfo = {
  id: string;
  name: string;
  role: string;
};

export type Scripture = {
  id: string;
  name: string;
  plain_role: string;
  desc: string;
  tier: number;
  invokers: number;
  held: Record<string, number>;
  consumed: Record<string, number>;
  quickbind_allowed: number;
  bound: number;
  unlocked: number;
  available: number;
  blocked_reason: string | null;
};

export type Objective = {
  text: string;
  done: number;
};

export type TierBar = {
  key: string;
  progress: number;
};

export type GuideSection = {
  title: string;
  body: string;
};

export type Records = {
  conversions: number;
  harvests: number;
  caches: number;
  daemons: number;
  cv_progress: number;
};

export type Data = {
  components: ComponentInfo[];
  slab: Record<string, number>;
  pool: Record<string, number>;
  slab_capacity: number;
  pool_capacity: number;
  focus: string | null;
  focus_change_ready: number;
  production: number;
  production_active: number;
  hierophant_active: number;
  hierophant_progress: number;
  quickbind_full: number;
  scripture: Scripture[];
  tier: number;
  tier_progress: TierBar[];
  objectives: Objective[];
  ark: string | null;
  schism: string | null;
  records: Records;
  guide: GuideSection[];
};

export const TIER_ORDER = [1, 2, 3, 4, 5];

export const TIER_NAMES: Record<number, string> = {
  1: 'Drivers',
  2: 'Scripts',
  3: 'Applications',
  4: 'Revenant',
  5: 'Judgement',
};
