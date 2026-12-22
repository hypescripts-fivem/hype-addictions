<template>
    <div class="flex h-full gap-3">
        <aside class="flex min-h-0 w-72 shrink-0 flex-col overflow-hidden rounded-xl border border-border bg-bg-surface">
            <form class="flex shrink-0 gap-2 border-b border-border p-3" @submit.prevent="admin.loadPlayers()">
                <div class="flex-1">
                    <Inputs v-model="admin.search" size="sm" placeholder="Name or identifier" />
                </div>
                <Button size="sm" variant="outline" type="submit" class="px-2" aria-label="Search"><Search class="size-4" /></Button>
            </form>

            <div class="flex min-h-0 flex-1 flex-col divide-y divide-border overflow-y-auto">
                <p v-if="!admin.players.length" class="py-8 text-center text-xs text-text-faint">No players found</p>

                <button
                    v-for="player in admin.players"
                    :key="player.identifier"
                    type="button"
                    :aria-current="admin.selected === player.identifier ? 'true' : undefined"
                    :class="[
                        'flex items-center gap-3 p-3 text-left transition-colors focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ring',
                        admin.selected === player.identifier ? 'bg-bg-muted' : 'hover:bg-bg-muted/50',
                    ]"
                    @click="admin.selected = player.identifier"
                >
                    <span class="flex min-w-0 flex-1 flex-col gap-1">
                        <span class="truncate text-xs font-medium text-text-primary">{{ player.name }}</span>
                        <span class="truncate text-xs text-text-faint">{{ player.identifier }}</span>
                    </span>
                    <Tag :variant="player.online ? 'success' : 'muted'">{{ player.online ? "Online" : "Offline" }}</Tag>
                </button>
            </div>
        </aside>

        <div class="flex min-h-0 min-w-0 flex-1 flex-col overflow-hidden rounded-xl border border-border bg-bg-surface">
            <div v-if="!selected" class="flex flex-1 flex-col items-center justify-center gap-1 text-xs">
                <p class="font-medium text-text-primary">Select a player</p>
                <p class="text-text-faint">Their addictions show up here</p>
            </div>

            <template v-else>
                <header class="flex shrink-0 items-center justify-between gap-3 border-b border-border px-4 py-3">
                    <h3 class="flex min-w-0 items-baseline gap-2 text-sm font-medium text-text-primary">
                        <span class="truncate">{{ selected.name }}</span>
                        <span class="truncate text-xs font-normal text-text-faint">{{ selected.identifier }}</span>
                    </h3>
                    <p v-if="error" role="alert" class="text-xs text-danger">{{ error }}</p>
                </header>

                <div class="flex min-h-0 flex-1 flex-col divide-y divide-border overflow-y-auto">
                    <section v-for="substance in substanceIds" :key="substance" class="flex flex-col gap-3 p-4">
                        <div class="flex items-center gap-2">
                            <h4 class="text-sm font-medium text-text-primary">{{ nameOf(substance) }}</h4>
                            <Tag v-if="record(substance)?.addicted" variant="default">Addicted</Tag>
                            <span class="ml-auto text-xs tabular-nums text-text-faint">{{ summaryOf(substance) }}</span>
                            <template v-if="record(substance)?.addicted">
                                <LevelBar class="ml-3" :level="record(substance)!.level" :withdrawal="inWithdrawal(substance)" />
                                <span class="w-10 text-right text-xs tabular-nums text-text-primary">{{ Math.round(record(substance)!.level) }}%</span>
                            </template>
                        </div>

                        <div class="flex items-center gap-2">
                            <label class="flex flex-1">
                                <span class="sr-only">{{ nameOf(substance) }} level</span>
                                <Slider v-model="levels[substance]" :min="0" :max="100" />
                            </label>
                            <span class="w-10 shrink-0 text-right text-xs tabular-nums text-text-muted">{{ levels[substance] }}%</span>
                            <Button size="sm" variant="outline" class="ml-2 shrink-0" :disabled="busy" @click="run(substance, 'set_level', levels[substance])">Set level</Button>
                            <Button size="sm" variant="outline" class="shrink-0" :disabled="busy" @click="run(substance, 'reset_puffs')">Reset counter</Button>
                            <Button size="sm" variant="outline" class="shrink-0" :disabled="busy || !record(substance)?.treatment" @click="run(substance, 'reset_treatment')">Reset treatment</Button>
                            <Button v-if="!record(substance)?.addicted" size="sm" variant="outline" class="w-36 shrink-0" :disabled="busy" @click="run(substance, 'set_addicted')">Make addicted</Button>
                            <DeleteButton v-else class="w-36" label="Remove addiction" :icon="false" :disabled="busy" @click="run(substance, 'clear_addiction')" />
                        </div>
                    </section>
                </div>
            </template>
        </div>
    </div>
</template>

<script setup lang="ts">
import DeleteButton from "@/components/admin/DeleteButton.vue";
import LevelBar from "@/components/LevelBar.vue";
import Tag from "@/components/Tag.vue";
import { computed, onMounted, reactive, ref, watch } from "vue";
import { Search } from "@lucide/vue";
import { Button, Inputs, Slider } from "@vezironi/veyra-ui";
import { useAdminStore, type PlayerAction } from "@/stores/admin";

const admin = useAdminStore();
const busy = ref(false);
const error = ref<string | null>(null);
const levels = reactive<Record<string, number>>({});

const selected = computed(() => admin.players.find((player) => player.identifier === admin.selected));
const substanceIds = computed(() => Object.keys(admin.settings?.substances ?? { weed: 1, alcohol: 1 }).sort());

function record(substance: string) {
    return selected.value?.records.find((entry) => entry.substance === substance);
}

function nameOf(substance: string): string {
    return admin.overview.find((row) => row.id === substance)?.label ?? substance.charAt(0).toUpperCase() + substance.slice(1);
}

function summaryOf(substance: string): string {
    const entry = record(substance);
    const counter = `Counter ${entry?.puffs ?? 0}`;
    if (!entry?.treatment) return `${counter} · No treatment`;

    const { doses, elapsed } = entry.treatment;
    return `${counter} · Treatment: ${doses} ${doses === 1 ? "dose" : "doses"}, ${Math.round(elapsed)} min`;
}

function inWithdrawal(substance: string): boolean {
    return (record(substance)?.level ?? 100) < (admin.settings?.substances?.[substance]?.withdrawalBelow ?? 0);
}

watch(selected, () => {
    error.value = null;
    for (const substance of substanceIds.value) levels[substance] = Math.round(record(substance)?.level ?? 0);
}, { immediate: true });

async function run(substance: string, action: PlayerAction, value?: number) {
    if (!selected.value) return;
    busy.value = true;
    error.value = await admin.playerAction(selected.value.identifier, substance, action, value);
    busy.value = false;
}

onMounted(() => admin.loadPlayers());
</script>
