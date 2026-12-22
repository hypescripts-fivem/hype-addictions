<template>
    <aside class="flex w-64 shrink-0 flex-col self-start overflow-hidden rounded-xl border border-border bg-bg-surface">
        <div class="flex flex-col gap-2 border-b border-border p-3">
            <form class="flex gap-2" @submit.prevent="add">
                <div class="flex-1"><Inputs v-model="name" size="sm" placeholder="new_item_name" /></div>
                <Button size="sm" variant="outline" type="submit" class="px-2" aria-label="Add" :disabled="!valid"><Plus class="size-4" /></Button>
            </form>
            <p class="text-xs text-text-faint">The item must also exist in your inventory</p>
        </div>

        <div class="flex flex-col divide-y divide-border">
            <button
                v-for="item in items"
                :key="item"
                type="button"
                :aria-current="model === item ? 'true' : undefined"
                :class="[
                    'flex h-9 items-center gap-2 px-3 text-left text-xs transition-colors focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-ring',
                    model === item ? 'bg-bg-muted text-text-primary' : 'text-text-muted hover:bg-bg-muted/50',
                ]"
                @click="model = item"
            >
                <span class="min-w-0 flex-1 truncate">{{ item }}</span>
                <span v-if="tag" class="text-text-faint">{{ tag(item) }}</span>
            </button>
        </div>
    </aside>
</template>

<script setup lang="ts">
import { computed, ref } from "vue";
import { Plus } from "@lucide/vue";
import { Button, Inputs } from "@vezironi/veyra-ui";

const props = defineProps<{ items: string[]; tag?: (item: string) => string }>();
const emit = defineEmits<{ add: [name: string] }>();
const model = defineModel<string | null>({ required: true });

const name = ref("");
const valid = computed(() => /^[A-Za-z0-9_]{1,64}$/.test(name.value) && !props.items.includes(name.value));

function add() {
    if (!valid.value) return;
    emit("add", name.value);
    model.value = name.value;
    name.value = "";
}
</script>
