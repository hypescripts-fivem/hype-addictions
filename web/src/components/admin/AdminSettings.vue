<template>
    <div class="flex gap-5 pb-24">
        <nav class="sticky top-0 flex w-48 shrink-0 flex-col gap-4 self-start" aria-label="Settings sections">
            <div v-for="group in groups" :key="group.label" class="flex flex-col gap-0.5">
                <p class="px-2.5 pb-1 text-[10px] font-semibold tracking-wider text-text-faint uppercase">{{ group.label }}</p>
                <button
                    v-for="item in group.items"
                    :key="item.value"
                    type="button"
                    :aria-current="tab === item.value ? 'page' : undefined"
                    :class="[
                        'flex items-center gap-2.5 rounded-lg px-2.5 py-1.5 text-left text-sm transition-colors',
                        'focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-ring',
                        tab === item.value
                            ? 'bg-bg-muted-hover font-medium text-text-primary'
                            : 'text-text-muted hover:bg-bg-muted hover:text-text-primary',
                    ]"
                    @click="tab = item.value"
                >
                    <component :is="item.icon" class="size-4 shrink-0" />
                    {{ item.label }}
                </button>
            </div>
        </nav>

        <div class="flex min-w-0 flex-1 flex-col gap-4">
            <header class="flex items-center gap-3">
                <div class="min-w-0 leading-tight">
                    <h2 class="text-base font-semibold text-text-primary">{{ current.label }}</h2>
                    <p class="text-xs text-text-faint">{{ current.description }}</p>
                </div>

                <div class="ml-auto flex shrink-0 items-center gap-2">
                    <Badge v-if="admin.overridden[tab]" variant="outline">Edited in game</Badge>
                    <Badge v-else variant="muted">Config file defaults</Badge>
                    <Button
                        size="sm"
                        :variant="confirmReset ? 'danger' : 'outline'"
                        :disabled="!admin.overridden[tab] || admin.saving"
                        @click="resetToDefault"
                    >
                        <RotateCcw class="size-3.5" /> {{ confirmReset ? "Click again to confirm" : "Reset to default" }}
                    </Button>
                </div>
            </header>

            <component :is="pages[tab]" v-if="draft" :draft="draft" />
        </div>

        <SaveBar :dirty="dirty || !!error" :error="error ?? undefined" :saving="admin.saving" @reset="discard" @save="save" />
    </div>
</template>

<script setup lang="ts">
import { computed, ref, watch, type Component } from "vue";
import { FlaskConical, Handshake, MessagesSquare, Package, Pill, RotateCcw, SlidersHorizontal, Store } from "@lucide/vue";
import { Badge, Button } from "@vezironi/veyra-ui";
import SaveBar from "@/components/SaveBar.vue";
import GeneralTab from "@/components/admin/settings/GeneralTab.vue";
import SubstancesTab from "@/components/admin/settings/SubstancesTab.vue";
import ProductsTab from "@/components/admin/settings/ProductsTab.vue";
import MedicinesTab from "@/components/admin/settings/MedicinesTab.vue";
import ShopsTab from "@/components/admin/settings/ShopsTab.vue";
import DealersTab from "@/components/admin/settings/DealersTab.vue";
import ChatTab from "@/components/admin/settings/ChatTab.vue";
import { useAdminStore, type SettingsSection } from "@/stores/admin";

const admin = useAdminStore();

interface SectionItem {
    value: SettingsSection;
    label: string;
    description: string;
    icon: Component;
}

const groups: { label: string; items: SectionItem[] }[] = [
    {
        label: "Addiction",
        items: [
            { value: "substances", label: "Substances", description: "Addiction, withdrawal, overdose and effects of each substance.", icon: FlaskConical },
            { value: "products", label: "Products", description: "Items that feed an addiction: joints, tools, edibles and grinders.", icon: Package },
            { value: "medicines", label: "Medicines", description: "Items that treat an addiction.", icon: Pill },
        ],
    },
    {
        label: "Economy",
        items: [
            { value: "shops", label: "Shops", description: "Stock, prices, shopkeepers and locations of each shop.", icon: Store },
            { value: "dealers", label: "Dealers", description: "Burner phone, SIM cards, deals and the dealers players can text.", icon: Handshake },
        ],
    },
    {
        label: "Phone",
        items: [
            { value: "chat", label: "HSChat", description: "The anonymous chat app, its referral NPC and moderation.", icon: MessagesSquare },
        ],
    },
    {
        label: "System",
        items: [
            { value: "general", label: "General", description: "Keys, usage rules, shop interaction, timing and test kits.", icon: SlidersHorizontal },
        ],
    },
];

const pages: Record<SettingsSection, Component> = {
    general: GeneralTab,
    substances: SubstancesTab,
    products: ProductsTab,
    medicines: MedicinesTab,
    shops: ShopsTab,
    dealers: DealersTab,
    chat: ChatTab,
};

const tab = ref<SettingsSection>("general");
const current = computed(() => groups.flatMap((group) => group.items).find((item) => item.value === tab.value)!);
const draft = ref<any>(null);
const error = ref<string | null>(null);
const confirmReset = ref(false);

const clone = <T>(value: T): T => JSON.parse(JSON.stringify(value ?? null));

const mapSections: SettingsSection[] = ["products", "medicines", "shops"];
const saved = computed(() => {
    const value = admin.settings?.[tab.value];
    return mapSections.includes(tab.value) && Array.isArray(value) ? {} : value;
});
const dirty = computed(() => draft.value !== null && JSON.stringify(draft.value) !== JSON.stringify(saved.value));

watch([tab, saved], () => {
    draft.value = clone(saved.value);
    error.value = null;
    confirmReset.value = false;
}, { immediate: true });

watch(draft, () => { error.value = null; }, { deep: true });

function discard() {
    draft.value = clone(saved.value);
    error.value = null;
}

async function save() {
    error.value = await admin.saveSettings(tab.value, draft.value);
}

async function resetToDefault() {
    if (!confirmReset.value) {
        confirmReset.value = true;
        return;
    }

    confirmReset.value = false;
    error.value = await admin.resetSettings(tab.value);
}
</script>
