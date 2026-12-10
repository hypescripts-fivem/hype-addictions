<template>
    <div class="flex flex-col gap-4">
        <div class="grid grid-cols-4 gap-3">
            <StatCard :icon="Users" label="Addicted players" :value="admin.summary.addictedPlayers" />
            <StatCard :icon="Wifi" label="Addicted & online" :value="admin.summary.addictedOnline" :suffix="`/ ${admin.summary.onlinePlayers} online`" />
            <StatCard :icon="TriangleAlert" label="In withdrawal now" :value="admin.summary.withdrawalOnline" />
            <StatCard :icon="Pill" label="In treatment now" :value="admin.summary.treatmentOnline" />
        </div>

        <EmptyState v-if="!admin.overview.length" title="No substances" description="Nothing is configured yet." :icon="FlaskConical" />

        <div v-else class="grid grid-cols-3 gap-3">
            <section v-for="row in admin.overview" :key="row.id" class="flex flex-col gap-3 rounded-2xl border border-border bg-bg-surface p-4">
                <header class="flex items-center gap-2">
                    <span class="flex size-8 items-center justify-center rounded-lg border border-border bg-bg-muted">
                        <component :is="iconOf(row.id)" class="size-4 text-text-muted" />
                    </span>
                    <div class="leading-tight">
                        <h3 class="text-sm font-semibold text-text-primary">{{ row.label }}</h3>
                        <p class="text-[11px] text-text-faint">{{ row.addictedTotal }} addicted in total</p>
                    </div>
                    <span
                        v-if="row.overdoseOnline"
                        class="ml-auto inline-flex items-center gap-1 rounded-full border border-danger/40 px-2 py-0.5 text-[10px] font-medium text-text-primary"
                    >
                        <Flame class="size-3 text-danger" /> {{ row.overdoseOnline }} overdosing
                    </span>
                </header>

                <div class="flex flex-col gap-1.5">
                    <div class="flex items-baseline justify-between">
                        <span class="text-xs text-text-muted">Online addicted</span>
                        <span class="text-lg font-semibold tabular-nums text-text-primary">{{ row.addictedOnline }}</span>
                    </div>
                    <div class="flex h-2 gap-0.5 overflow-hidden rounded-full bg-bg-muted">
                        <span
                            v-for="part in split(row).filter((entry) => entry.value > 0)"
                            :key="part.key"
                            :title="`${part.label}: ${part.value}`"
                            class="h-full"
                            :class="part.bar"
                            :style="{ width: `${part.share}%` }"
                        />
                    </div>
                    <ul class="flex flex-wrap gap-x-3 gap-y-1 text-[11px] text-text-muted">
                        <li v-for="part in split(row)" :key="part.key" class="flex items-center gap-1">
                            <span class="size-2 rounded-full" :class="part.bar" />
                            {{ part.label }} <b class="font-semibold tabular-nums text-text-primary">{{ part.value }}</b>
                        </li>
                    </ul>
                </div>

                <div class="flex flex-col gap-1.5">
                    <div class="flex items-baseline justify-between">
                        <span class="text-xs text-text-muted">Average bar (online)</span>
                        <span class="text-xs font-semibold tabular-nums text-text-primary">{{ row.addictedOnline ? `${row.averageLevel}%` : "—" }}</span>
                    </div>
                    <div class="h-1.5 overflow-hidden rounded-full bg-bg-muted">
                        <div class="h-full rounded-full bg-text-muted" :style="{ width: `${row.addictedOnline ? row.averageLevel : 0}%` }" />
                    </div>
                </div>
            </section>
        </div>

        <div class="grid grid-cols-3 gap-3">
            <section class="col-span-2 flex flex-col gap-3 rounded-2xl border border-border bg-bg-surface p-4">
                <header class="flex items-center gap-2">
                    <h3 class="flex items-center gap-2 text-sm font-semibold text-text-primary">
                        <TriangleAlert class="size-4 text-text-muted" /> In withdrawal now
                    </h3>
                    <span class="text-xs text-text-faint">Online players, worst first. Click to open.</span>
                </header>

                <p v-if="!admin.crisis.length" class="py-6 text-center text-xs text-text-faint">Nobody is in withdrawal right now.</p>

                <table v-else class="w-full text-left text-xs">
                    <thead class="text-[11px] text-text-faint">
                        <tr class="border-b border-border">
                            <th class="pb-2 font-medium">Player</th>
                            <th class="pb-2 font-medium">Substance</th>
                            <th class="pb-2 font-medium">Severity</th>
                            <th class="pb-2 text-right font-medium">Bar</th>
                        </tr>
                    </thead>
                    <tbody>
                        <tr
                            v-for="entry in admin.crisis"
                            :key="`${entry.identifier}-${entry.substance}`"
                            class="cursor-pointer border-b border-border/60 last:border-0 hover:bg-bg-muted"
                            @click="admin.openPlayer(entry.identifier, entry.name)"
                        >
                            <td class="py-2 pr-2">
                                <span class="font-medium text-text-primary">{{ entry.name }}</span>
                                <span class="ml-1.5 text-text-faint">#{{ entry.source }}</span>
                            </td>
                            <td class="py-2 pr-2 text-text-muted">{{ entry.label }}</td>
                            <td class="py-2 pr-2">
                                <span class="inline-flex items-center gap-1 text-text-primary">
                                    <TriangleAlert class="size-3" :class="severity(entry.tier).icon" />
                                    {{ severity(entry.tier).label }}
                                </span>
                            </td>
                            <td class="py-2 text-right tabular-nums text-text-primary">{{ entry.level }}%</td>
                        </tr>
                    </tbody>
                </table>
            </section>

            <section class="flex flex-col gap-3 rounded-2xl border border-border bg-bg-surface p-4">
                <h3 class="flex items-center gap-2 text-sm font-semibold text-text-primary">
                    <Smartphone class="size-4 text-text-muted" /> Phones & deals
                </h3>
                <ul class="flex flex-col">
                    <li v-for="stat in economy" :key="stat.label" class="flex items-center gap-2.5 border-b border-border/60 py-2 last:border-0">
                        <component :is="stat.icon" class="size-3.5 text-text-faint" />
                        <span class="text-xs text-text-muted">{{ stat.label }}</span>
                        <span class="ml-auto text-sm font-semibold tabular-nums text-text-primary">{{ stat.value }}</span>
                    </li>
                </ul>
            </section>
        </div>
    </div>
</template>

<script setup lang="ts">
import { computed, type Component } from "vue";
import {
    Cigarette, FlaskConical, Flame, Gem, Handshake, Leaf, MessagesSquare, Phone, PhoneCall, Pill, ShieldCheck, Smartphone, Snowflake, Store,
    Syringe, TriangleAlert, Users, Wifi, Wine,
} from "@lucide/vue";
import { EmptyState, StatCard } from "@vezironi/veyra-ui";
import { useAdminStore, type OverviewRow } from "@/stores/admin";

const admin = useAdminStore();

const ICONS: Record<string, Component> = {
    weed: Leaf, alcohol: Wine, nicotine: Cigarette, meth: Gem, cocaine: Snowflake, heroin: Syringe,
};
const iconOf = (id: string) => ICONS[id] ?? FlaskConical;

function split(row: OverviewRow) {
    const total = Math.max(row.addictedOnline, 1);
    const withdrawal = Math.min(row.withdrawalOnline, row.addictedOnline);
    const treatment = Math.min(row.treatmentOnline, row.addictedOnline - withdrawal);
    const stable = Math.max(0, row.addictedOnline - withdrawal - treatment);
    return [
        { key: "withdrawal", label: "Withdrawal", value: withdrawal, share: (withdrawal / total) * 100, bar: "bg-warning" },
        { key: "treatment", label: "Treatment", value: treatment, share: (treatment / total) * 100, bar: "bg-info" },
        { key: "stable", label: "Stable", value: stable, share: (stable / total) * 100, bar: "bg-text-faint" },
    ];
}

function severity(tier: number) {
    if (tier >= 3) return { label: "Severe", icon: "text-danger" };
    if (tier === 2) return { label: "Moderate", icon: "text-warning" };
    return { label: "Mild", icon: "text-text-faint" };
}

const economy = computed(() => [
    { icon: Handshake, label: "Dealer meetings going on", value: admin.economy.activeDeals },
    { icon: Phone, label: "Phones open now", value: admin.economy.openPhones },
    { icon: Smartphone, label: "Phones in circulation", value: admin.economy.phones },
    { icon: ShieldCheck, label: "Active VPNs", value: admin.economy.vpnActive },
    { icon: PhoneCall, label: "Calls today", value: admin.economy.callsToday },
    { icon: MessagesSquare, label: "HSChat accounts", value: admin.economy.chatAccounts },
    { icon: Store, label: "Open HSChat listings", value: admin.economy.listings },
]);
</script>
