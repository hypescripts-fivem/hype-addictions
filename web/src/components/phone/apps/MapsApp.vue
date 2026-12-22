<template>
    <div class="relative flex flex-1 flex-col">
        <div class="min-h-0 flex-1">
            <GameMap ref="mapRef" :blips="blips" :route="deal || phone.pin ? phone.routeLine : []" :min-zoom="1" :max-zoom="4" />
        </div>

        <button type="button" class="locate" aria-label="Center on me" @click="centerOnMe">
            <LocateFixed class="size-4" />
        </button>

        <div class="card">
            <template v-if="deal">
                <div class="flex items-center gap-2">
                    <span class="dot" />
                    <div class="min-w-0 flex-1 leading-tight">
                        <p class="truncate text-[12px] font-semibold">{{ deal.name }}</p>
                        <p class="text-[10px] opacity-70">
                            {{ distance }} ·
                            <span :class="{ 'text-[#f28b82]': !deal.met && (deal.seconds ?? 0) < 60 }">{{ deal.met ? "Talking" : timeLeft }}</span>
                        </p>
                    </div>
                    <button type="button" class="route" @click="routeTo">
                        <Route class="size-3.5" /> Go
                    </button>
                </div>
            </template>
            <div v-else-if="phone.pin" class="flex items-center gap-2">
                <span class="dot pin" />
                <div class="min-w-0 flex-1 leading-tight">
                    <p class="truncate text-[12px] font-semibold">@{{ phone.pin.label }}</p>
                    <p class="text-[10px] opacity-70">Shared location · GPS set</p>
                </div>
                <button type="button" class="route clear" aria-label="Clear" @click="phone.pin = null"><X class="size-3.5" /></button>
            </div>
            <p v-else class="text-center text-[10px] opacity-70">No meeting set. Make a deal in Messages.</p>
        </div>
    </div>
</template>

<script setup lang="ts">
import { computed, onMounted, ref, watch } from "vue";
import { LocateFixed, Route, X } from "@lucide/vue";
import GameMap, { type MapBlip } from "@/components/map/GameMap.vue";
import { usePhoneStore } from "@/stores/phone";

const phone = usePhoneStore();
const mapRef = ref<InstanceType<typeof GameMap>>();
const deal = computed(() => phone.gps);

const blips = computed<MapBlip[]>(() => {
    const list: MapBlip[] = [];
    if (phone.position) list.push({ id: "me", coords: phone.position, label: "You", color: "#1a73e8" });
    if (deal.value?.point) list.push({ id: "meet", coords: deal.value.point, label: deal.value.name, color: "#ea4335" });
    if (phone.pin) list.push({ id: "pin", coords: { x: phone.pin.x, y: phone.pin.y }, label: `@${phone.pin.label}`, color: "#0b7a75" });
    return list;
});

const distance = computed(() => {
    const metres = deal.value?.distance ?? 0;
    return metres >= 1000 ? `${(metres / 1000).toFixed(1)} km` : `${metres} m`;
});

const timeLeft = computed(() => {
    const seconds = deal.value?.seconds ?? 0;
    return `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`;
});

function centerOnMe() {
    if (phone.position) mapRef.value?.focus(phone.position, 3);
}

function routeTo() {
    phone.route();
    if (deal.value?.point) mapRef.value?.focus(deal.value.point, 3);
}

let centered = false;
function centerOnce() {
    if (centered || !phone.position || !mapRef.value) return;
    centered = true;
    mapRef.value.focus(phone.position, 3);
}

watch(() => phone.position, centerOnce);
onMounted(() => setTimeout(() => {
    if (!deal.value && phone.pin && mapRef.value) {
        centered = true;
        mapRef.value.focus({ x: phone.pin.x, y: phone.pin.y }, 3);
    } else {
        centerOnce();
    }
}, 50));
</script>

<style scoped>
.locate {
    position: absolute;
    top: 8px;
    right: 8px;
    z-index: 1000;
    width: 28px;
    height: 28px;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 999px;
    background: #1e1e1e;
    box-shadow: 0 2px 6px rgba(0, 0, 0, 0.4);
}

.card {
    position: absolute;
    left: 8px;
    right: 8px;
    bottom: 8px;
    z-index: 1000;
    padding: 8px 10px;
    border-radius: 14px;
    background: rgba(30, 30, 30, 0.94);
    box-shadow: 0 4px 12px rgba(0, 0, 0, 0.45);
}

.dot {
    width: 10px;
    height: 10px;
    flex: none;
    border-radius: 999px;
    background: #ea4335;
    box-shadow: 0 0 0 3px rgba(234, 67, 53, 0.3);
}

.dot.pin {
    background: #0b7a75;
    box-shadow: 0 0 0 3px rgba(11, 122, 117, 0.35);
}

.route.clear {
    background: #3c4043;
    padding: 0 8px;
}

.route {
    flex: none;
    height: 26px;
    display: flex;
    align-items: center;
    gap: 4px;
    padding: 0 10px;
    border-radius: 999px;
    background: #1a73e8;
    font-size: 11px;
    font-weight: 600;
}

:deep(.absolute.right-3.bottom-3) {
    bottom: 64px;
    right: 8px;
}
</style>
