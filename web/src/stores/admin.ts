import { defineStore } from "pinia";
import { ref } from "vue";
import { asList, fetchNui, isNative, onNuiMessage } from "@/utils/nui";
import { useAppStore } from "@/stores/app";
import { mockOverview, mockPlayers, mockPresets, mockSettings } from "@/components/admin/mock";

export type AdminSection = "overview" | "players" | "settings";
export type SettingsSection = "general" | "substances" | "products" | "medicines" | "shops" | "dealers" | "chat";
export const settingsSections: SettingsSection[] = ["general", "substances", "products", "medicines", "shops", "dealers", "chat"];

export interface OverviewRow {
    id: string;
    label: string;
    addictedTotal: number;
    addictedOnline: number;
    withdrawalOnline: number;
    treatmentOnline: number;
    overdoseOnline: number;
    averageLevel: number;
}

export interface OverviewSummary {
    addictedPlayers: number;
    onlinePlayers: number;
    addictedOnline: number;
    withdrawalOnline: number;
    treatmentOnline: number;
}

export interface CrisisRow {
    source: number;
    identifier: string;
    name: string;
    substance: string;
    label: string;
    level: number;
    tier: number;
}

export interface OverviewEconomy {
    activeDeals: number;
    openPhones: number;
    phones: number;
    vpnActive: number;
    chatAccounts: number;
    listings: number;
    callsToday: number;
}

export interface OverviewData {
    substances: OverviewRow[];
    summary: OverviewSummary;
    crisis: CrisisRow[];
    economy: OverviewEconomy;
}

const emptySummary = (): OverviewSummary => ({ addictedPlayers: 0, onlinePlayers: 0, addictedOnline: 0, withdrawalOnline: 0, treatmentOnline: 0 });
const emptyEconomy = (): OverviewEconomy => ({ activeDeals: 0, openPhones: 0, phones: 0, vpnActive: 0, chatAccounts: 0, listings: 0, callsToday: 0 });

export interface PlayerRecord {
    substance: string;
    addicted: boolean;
    level: number;
    puffs: number;
    treatment?: { doses: number; elapsed: number } | null;
}

export interface AdminPlayer {
    identifier: string;
    name: string;
    online: boolean;
    source?: number;
    records: PlayerRecord[];
}

export type PlayerAction = "set_level" | "set_addicted" | "clear_addiction" | "reset_puffs" | "reset_treatment";

export type SettingsMap = Record<SettingsSection, any>;

export interface EffectPresets {
    screens: { label: string; name: string; looped: boolean }[];
    timecycles: { label: string; name: string }[];
    anims: { label: string; dict: string; clip: string; flag: number; seconds: number }[];
    walks: { label: string; name: string }[];
    shakes: { label: string; name: string }[];
}

export type PreviewKind = "screen" | "timecycle" | "anim" | "walk" | "shake" | "stage" | "blackout";

const emptyPresets = (): EffectPresets => ({ screens: [], timecycles: [], anims: [], walks: [], shakes: [] });

export const useAdminStore = defineStore("admin", () => {
    const section = ref<AdminSection>("overview");
    const overview = ref<OverviewRow[]>([]);
    const summary = ref<OverviewSummary>(emptySummary());
    const crisis = ref<CrisisRow[]>([]);
    const economy = ref<OverviewEconomy>(emptyEconomy());
    const players = ref<AdminPlayer[]>([]);
    const search = ref("");
    const selected = ref<string | null>(null);
    const settings = ref<SettingsMap | null>(null);
    const defaults = ref<SettingsMap | null>(null);
    const overridden = ref<Record<SettingsSection, boolean>>({} as Record<SettingsSection, boolean>);
    const saving = ref(false);
    const error = ref<string | null>(null);
    const presets = ref<EffectPresets>(emptyPresets());
    const previewing = ref<{ label: string; seconds: number } | null>(null);
    let mockPreviewTimer: ReturnType<typeof setTimeout> | undefined;

    async function loadOverview() {
        const response = await fetchNui<OverviewData>("admin:overview", {}, mockOverview);
        if (!response.success) return;

        const data = response.data;
        overview.value = asList<OverviewRow>(data?.substances);
        summary.value = { ...emptySummary(), ...(data?.summary ?? {}) };
        crisis.value = asList<CrisisRow>(data?.crisis);
        economy.value = { ...emptyEconomy(), ...(data?.economy ?? {}) };
    }

    function openPlayer(identifier: string, name: string) {
        search.value = name;
        selected.value = identifier;
        section.value = "players";
    }

    async function loadPlayers() {
        const response = await fetchNui<{ players: AdminPlayer[] }>("admin:players", { search: search.value }, { players: mockPlayers });
        if (!response.success) return;

        players.value = asList<AdminPlayer>(response.data?.players).map((player) => ({
            ...player,
            records: asList<PlayerRecord>(player.records),
        }));
    }

    async function playerAction(identifier: string, substance: string, action: PlayerAction, value?: number) {
        const response = await fetchNui("admin:player-action", { identifier, substance, action, value }, {});
        if (!response.success) return response.error ?? "Action failed.";

        await loadPlayers();
        return null;
    }

    async function loadSettings() {
        const response = await fetchNui<{ settings: SettingsMap; defaults: SettingsMap; overridden: Record<SettingsSection, boolean>; presets?: EffectPresets }>(
            "admin:settings", {}, { settings: mockSettings(), defaults: mockSettings(), overridden: {} as Record<SettingsSection, boolean>, presets: mockPresets });
        if (!response.success || !response.data) return;

        settings.value = response.data.settings;
        defaults.value = response.data.defaults;
        overridden.value = response.data.overridden ?? ({} as Record<SettingsSection, boolean>);

        const raw = response.data.presets;
        presets.value = {
            screens: asList(raw?.screens),
            timecycles: asList(raw?.timecycles),
            anims: asList(raw?.anims),
            walks: asList(raw?.walks),
            shakes: asList(raw?.shakes),
        };
    }

    async function preview(kind: PreviewKind, effect: unknown, label: string) {
        const plain = JSON.parse(JSON.stringify(effect ?? {}));
        const response = await fetchNui<{ seconds: number }>("admin:preview", { kind, effect: plain }, { seconds: 3 });
        if (!response.success) return response.error ?? "Preview failed.";

        const seconds = Number(response.data?.seconds ?? 8);
        previewing.value = { label, seconds };

        if (!isNative) {
            clearTimeout(mockPreviewTimer);
            mockPreviewTimer = setTimeout(() => (previewing.value = null), seconds * 1000);
        }
        return null;
    }

    async function stopPreview() {
        await fetchNui("admin:preview-stop", {}, {});
        previewing.value = null;
    }

    onNuiMessage("admin:preview-end", () => {
        previewing.value = null;
    });

    async function saveSettings(target: SettingsSection, value: unknown) {
        saving.value = true;
        const response = await fetchNui("admin:save-settings", { section: target, value }, {});
        saving.value = false;

        if (!response.success) return response.error ?? "Could not save.";
        await loadSettings();
        return null;
    }

    async function resetSettings(target: SettingsSection) {
        saving.value = true;
        const response = await fetchNui("admin:reset-settings", { section: target }, {});
        saving.value = false;

        if (!response.success) return response.error ?? "Could not reset.";
        await loadSettings();
        return null;
    }

    async function refresh() {
        error.value = null;
        await Promise.all([loadOverview(), loadPlayers(), loadSettings()]);
    }

    onNuiMessage("admin:open", () => {
        section.value = "overview";
        previewing.value = null;
        selected.value = null;
        useAppStore().open("admin");
        refresh();
    });

    return {
        section, overview, summary, crisis, economy, players, search, selected, settings, defaults, overridden, saving, error, presets, previewing,
        loadOverview, openPlayer, loadPlayers, playerAction, loadSettings, saveSettings, resetSettings, refresh, preview, stopPreview,
    };
});
