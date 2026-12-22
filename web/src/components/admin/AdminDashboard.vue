<template>
    <div class="flex min-h-full flex-col gap-4">
        <StatStrip :stats="stats" />

        <Panel title="Substances" :count="admin.overview.length" class="shrink-0">
            <template #actions>
                <ul class="flex items-center gap-4 text-xs text-text-muted">
                    <li v-for="part in parts" :key="part.key" class="flex items-center gap-1.5">
                        <span class="size-1.5 rounded-full" :class="part.bar" /> {{ part.label }}
                    </li>
                </ul>
            </template>

            <p v-if="!admin.overview.length" class="py-8 text-center text-xs text-text-faint">No substances configured</p>

            <table v-else class="w-full table-fixed text-left text-xs">
                <thead class="text-text-faint">
                    <tr class="border-b border-border">
                        <th class="w-52 px-4 py-2 font-normal">Substance</th>
                        <th class="w-20 py-2 pr-4 text-right font-normal">All</th>
                        <th class="w-20 py-2 pr-6 text-right font-normal">Online</th>
                        <th class="py-2 pr-6 font-normal">State of online players</th>
                        <th class="w-24 py-2 pr-6 text-right font-normal">Overdosing</th>
                        <th class="w-44 py-2 pr-4 font-normal">Average level</th>
                    </tr>
                </thead>
                <tbody class="divide-y divide-border">
                    <tr v-for="row in admin.overview" :key="row.id" class="h-12">
                        <td class="px-4">
                            <span class="flex items-center gap-2.5 text-sm font-medium text-text-primary">
                                <component :is="iconOf(row.id)" class="size-4 shrink-0 text-text-faint" />
                                <span class="truncate">{{ row.label }}</span>
                            </span>
                        </td>
                        <td class="pr-4 text-right tabular-nums text-text-muted">{{ row.addictedTotal }}</td>
                        <td class="pr-6 text-right text-sm font-medium tabular-nums text-text-primary">{{ row.addictedOnline }}</td>
                        <td class="pr-6">
                            <!-- Each segment holds its own count, its width is its share of the online players -->
                            <div v-if="row.addictedOnline" class="flex h-6 gap-0.5 overflow-hidden rounded-md">
                                <span
                                    v-for="part in split(row)"
                                    :key="part.key"
                                    :title="`${part.label}: ${part.value}`"
                                    class="flex min-w-6 items-center px-2 font-medium tabular-nums"
                                    :class="[part.bar, part.text]"
                                    :style="{ flex: `${part.value} 1 0%` }"
                                >
                                    {{ part.value }}
                                </span>
                            </div>
                            <span v-else class="text-text-faint">Nobody online</span>
                        </td>
                        <td class="pr-6 text-right tabular-nums" :class="row.overdoseOnline ? 'font-medium text-danger' : 'text-text-faint'">{{ row.overdoseOnline }}</td>
                        <td class="pr-4">
                            <span v-if="row.addictedOnline" class="flex items-center justify-between gap-3">
                                <LevelBar :level="row.averageLevel" />
                                <span class="tabular-nums text-text-primary">{{ row.averageLevel }}%</span>
                            </span>
                            <span v-else class="text-text-faint">—</span>
                        </td>
                    </tr>
                </tbody>
            </table>
        </Panel>

        <div class="grid min-h-80 flex-1 grid-cols-[1.8fr_1fr] gap-3">
            <Panel title="In withdrawal now" :count="admin.crisis.length">
                <p v-if="!admin.crisis.length" class="py-8 text-center text-xs text-text-faint">Nobody online is in withdrawal</p>

                <div v-else class="min-h-0 overflow-y-auto">
                    <button
                        v-for="entry in admin.crisis"
                        :key="`${entry.identifier}-${entry.substance}`"
                        type="button"
                        class="grid h-11 w-full grid-cols-[1.4fr_1fr_6rem_10rem] items-center gap-4 border-b border-border px-4 text-left text-xs transition-colors hover:bg-bg-muted focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ring"
                        @click="admin.openPlayer(entry.identifier, entry.name)"
                    >
                        <span class="truncate font-medium text-text-primary">
                            {{ entry.name }} <span class="ml-1 font-normal tabular-nums text-text-faint">#{{ entry.source }}</span>
                        </span>
                        <span class="truncate text-text-muted">{{ entry.label }}</span>
                        <span><Tag v-bind="severity(entry.tier).props">{{ severity(entry.tier).label }}</Tag></span>
                        <span class="flex items-center justify-between gap-3">
                            <LevelBar :level="entry.level" withdrawal />
                            <span class="tabular-nums text-text-primary">{{ entry.level.toFixed(1) }}%</span>
                        </span>
                    </button>
                </div>
            </Panel>

            <Panel title="Phones and deals">
                <dl class="min-h-0 divide-y divide-border overflow-y-auto">
                    <div v-for="stat in economy" :key="stat.label" class="flex h-10 items-center justify-between gap-3 px-4 text-xs">
                        <dt class="text-text-muted">{{ stat.label }}</dt>
                        <dd class="font-medium tabular-nums text-text-primary">{{ stat.value }}</dd>
                    </div>
                </dl>
            </Panel>
        </div>
    </div>
</template>

<script setup lang="ts">
import { computed, type Component } from "vue";
import { Cigarette, FlaskConical, Gem, Leaf, Snowflake, Syringe, Wine } from "@lucide/vue";
import LevelBar from "@/components/LevelBar.vue";
import Panel from "@/components/Panel.vue";
import StatStrip from "@/components/StatStrip.vue";
import Tag from "@/components/Tag.vue";
import { useAdminStore, type OverviewRow } from "@/stores/admin";

const admin = useAdminStore();

const ICONS: Record<string, Component> = {
    weed: Leaf, alcohol: Wine, nicotine: Cigarette, meth: Gem, cocaine: Snowflake, heroin: Syringe,
};
const iconOf = (id: string) => ICONS[id] ?? FlaskConical;

const stats = computed(() => [
    { label: "Addicted players", value: admin.summary.addictedPlayers },
    { label: "Addicted and online", value: `${admin.summary.addictedOnline} / ${admin.summary.onlinePlayers}` },
    { label: "In withdrawal now", value: admin.summary.withdrawalOnline, color: admin.summary.withdrawalOnline ? "var(--color-withdrawal)" : undefined },
    { label: "In treatment now", value: admin.summary.treatmentOnline },
]);

const parts = [
    { key: "withdrawal", label: "Withdrawal", bar: "bg-withdrawal", text: "text-text-inverse" },
    { key: "treatment", label: "Treatment", bar: "bg-info", text: "text-text-inverse" },
    { key: "stable", label: "Stable", bar: "bg-text-faint/45", text: "text-text-primary" },
] as const;

function split(row: OverviewRow) {
    const withdrawal = Math.min(row.withdrawalOnline, row.addictedOnline);
    const treatment = Math.min(row.treatmentOnline, row.addictedOnline - withdrawal);
    const values = { withdrawal, treatment, stable: Math.max(0, row.addictedOnline - withdrawal - treatment) };
    return parts.map((part) => ({ ...part, value: values[part.key] })).filter((part) => part.value > 0);
}

function severity(tier: number): { label: string; props: { variant?: "danger" | "muted"; color?: string } } {
    if (tier >= 3) return { label: "Severe", props: { variant: "danger" } };
    if (tier === 2) return { label: "Moderate", props: { color: "var(--color-withdrawal)" } };
    return { label: "Mild", props: { variant: "muted" } };
}

const economy = computed(() => [
    { label: "Dealer meetings going on", value: admin.economy.activeDeals },
    { label: "Phones open now", value: admin.economy.openPhones },
    { label: "Phones in circulation", value: admin.economy.phones },
    { label: "Active VPNs", value: admin.economy.vpnActive },
    { label: "Calls today", value: admin.economy.callsToday },
    { label: "HSChat accounts", value: admin.economy.chatAccounts },
    { label: "Open HSChat listings", value: admin.economy.listings },
]);
</script>
