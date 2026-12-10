<template>
    <div class="flex h-full gap-4">
        <aside class="flex w-80 shrink-0 flex-col gap-3">
            <form class="flex gap-2" @submit.prevent="admin.loadPlayers()">
                <div class="flex-1">
                    <Inputs v-model="admin.search" size="sm" placeholder="Search name or identifier" />
                </div>
                <Button size="sm" variant="secondary" type="submit"><Search class="size-4" /></Button>
            </form>

            <div class="flex min-h-0 flex-1 flex-col gap-1.5 overflow-y-auto">
                <EmptyState v-if="!admin.players.length" title="No players" description="Nobody has used anything yet." :icon="Users" />

                <button
                    v-for="player in admin.players"
                    :key="player.identifier"
                    type="button"
                    :class="[
                        'flex items-center gap-3 rounded-xl border px-3 py-2 text-left transition-colors',
                        admin.selected === player.identifier ? 'border-text-faint bg-bg-muted' : 'border-border bg-bg-surface hover:bg-bg-muted',
                    ]"
                    @click="admin.selected = player.identifier"
                >
                    <div class="min-w-0 flex-1 leading-tight">
                        <p class="truncate text-sm font-medium text-text-primary">{{ player.name }}</p>
                        <p class="truncate text-xs text-text-faint">{{ player.identifier }}</p>
                    </div>
                    <Badge :variant="player.online ? 'success' : 'muted'" dot>{{ player.online ? "Online" : "Offline" }}</Badge>
                </button>
            </div>
        </aside>

        <div class="min-w-0 flex-1">
            <EmptyState v-if="!selected" title="Pick a player" description="Their addictions show up here." :icon="UserRound" />

            <div v-else class="flex flex-col gap-3">
                <p v-if="error" class="text-xs text-danger">{{ error }}</p>

                <section
                    v-for="substance in substanceIds"
                    :key="substance"
                    class="flex flex-col gap-4 rounded-2xl border border-border bg-bg-surface p-4"
                >
                    <div class="flex items-center gap-2">
                        <h3 class="text-sm font-semibold capitalize text-text-primary">{{ substance }}</h3>
                        <Badge :variant="record(substance)?.addicted ? 'danger' : 'muted'">
                            {{ record(substance)?.addicted ? "Addicted" : "Not addicted" }}
                        </Badge>
                        <span class="ml-auto text-xs text-text-faint">
                            Counter {{ record(substance)?.puffs ?? 0 }}
                            · Treatment {{ record(substance)?.treatment ? `${record(substance)!.treatment!.doses} dose(s), ${Math.round(record(substance)!.treatment!.elapsed)} min` : "none" }}
                        </span>
                    </div>

                    <div class="flex items-end gap-3">
                        <div class="flex-1">
                            <Slider v-model="levels[substance]" :min="0" :max="100" label="Bar" show-value />
                        </div>
                        <Button size="sm" variant="secondary" :disabled="busy" @click="run(substance, 'set_level', levels[substance])">Apply bar</Button>
                    </div>

                    <div class="flex flex-wrap gap-2">
                        <Button v-if="!record(substance)?.addicted" size="sm" variant="outline" :disabled="busy" @click="run(substance, 'set_addicted')">Make addicted</Button>
                        <DeleteButton v-else label="Remove addiction" :disabled="busy" @click="run(substance, 'clear_addiction')" />
                        <Button size="sm" variant="outline" :disabled="busy" @click="run(substance, 'reset_puffs')">Reset counter</Button>
                        <Button size="sm" variant="outline" :disabled="busy || !record(substance)?.treatment" @click="run(substance, 'reset_treatment')">Reset treatment</Button>
                    </div>
                </section>
            </div>
        </div>
    </div>
</template>

<script setup lang="ts">
import DeleteButton from "@/components/admin/DeleteButton.vue";
import { computed, onMounted, reactive, ref, watch } from "vue";
import { Search, UserRound, Users } from "@lucide/vue";
import { Badge, Button, EmptyState, Inputs, Slider } from "@vezironi/veyra-ui";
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
