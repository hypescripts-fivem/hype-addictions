<template>
    <main class="hud-ui panel-enter flex w-[28rem] flex-col overflow-hidden rounded-2xl border border-border bg-bg-base">
        <header class="flex h-14 shrink-0 items-center gap-3 border-b border-border pr-3 pl-4">
            <h2 class="truncate text-sm font-medium text-text-primary">{{ shop.data.title }}</h2>
            <Button variant="secondary" size="sm" class="ml-auto p-2.5" aria-label="Close" @click="app.close()">
                <X class="size-4" />
            </Button>
        </header>

        <section class="flex max-h-[28rem] flex-col divide-y divide-border overflow-y-auto">
            <p v-if="!shop.data.items.length" class="py-12 text-center text-xs text-text-faint">Nothing for sale</p>

            <div v-for="row in shop.data.items" :key="row.item" class="flex items-center gap-3 px-4 py-3">
                <div class="flex min-w-0 flex-1 flex-col gap-1">
                    <p class="truncate text-sm font-medium text-text-primary">{{ row.label }}</p>
                    <p class="text-xs tabular-nums text-text-faint">{{ shop.data.currency }}{{ row.price }} each</p>
                </div>

                <div class="w-16 shrink-0">
                    <Inputs
                        type="number"
                        size="sm"
                        :min="1"
                        :max="10"
                        :aria-label="`${row.label} amount`"
                        :model-value="amounts[row.item] ?? 1"
                        @update:model-value="setAmount(row.item, $event)"
                    />
                </div>

                <Button size="sm" variant="solid" class="w-24 shrink-0 tabular-nums" :disabled="shop.buying !== null" @click="shop.buy(row.item, amounts[row.item] ?? 1)">
                    Buy {{ shop.data.currency }}{{ row.price * (amounts[row.item] ?? 1) }}
                </Button>
            </div>
        </section>

        <p v-if="shop.error" role="alert" class="border-t border-border px-4 py-3 text-xs text-danger">{{ shop.error }}</p>
    </main>
</template>

<script setup lang="ts">
import { reactive } from "vue";
import { X } from "@lucide/vue";
import { Button, Inputs } from "@vezironi/veyra-ui";
import { useAppStore } from "@/stores/app";
import { useShopStore } from "@/stores/shop";

const app = useAppStore();
const shop = useShopStore();
const amounts = reactive<Record<string, number>>({});

function setAmount(item: string, value: string | number | undefined) {
    const amount = Math.round(Number(value));
    amounts[item] = Number.isFinite(amount) ? Math.min(10, Math.max(1, amount)) : 1;
}
</script>
