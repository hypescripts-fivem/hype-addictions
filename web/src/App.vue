<template>
    <HackOsDui v-if="isHackOsDui" />

    <template v-else>
        <AddictionHud />

        <BurnerPhone v-if="phone.open" />


        <MeetView v-if="app.view === 'meet'" />
        <NpcDialogView v-else-if="app.view === 'npc'" />
        <TestView v-else-if="app.view === 'test'" />
        <HackOsView v-else-if="app.view === 'hackos'" />

        <div v-else-if="app.view !== 'none'" class="fixed inset-0 flex items-center justify-center font-sans">
            <ShopView v-if="app.view === 'shop'" />
            <AdminView v-else-if="app.view === 'admin'" />
        </div>
    </template>
</template>

<script setup lang="ts">
import { onBeforeUnmount, onMounted } from "vue";
import AddictionHud from "@/components/AddictionHud.vue";
import ShopView from "@/pages/ShopView.vue";
import AdminView from "@/pages/AdminView.vue";
import MeetView from "@/pages/MeetView.vue";
import NpcDialogView from "@/pages/NpcDialogView.vue";
import BurnerPhone from "@/components/phone/BurnerPhone.vue";
import TestView from "@/pages/TestView.vue";
import HackOsView from "@/pages/HackOsView.vue";
import HackOsDui from "@/components/hackos/HackOsDui.vue";
import { useAppStore } from "@/stores/app";
import { useAdminStore } from "@/stores/admin";
import { useShopStore } from "@/stores/shop";
import { usePhoneStore } from "@/stores/phone";
import { useMeetStore } from "@/stores/meet";
import { useTestsStore } from "@/stores/tests";
import { useNpcStore } from "@/stores/npc";
import { useChatStore } from "@/stores/chat";
import { useCallsStore } from "@/stores/calls";
import { useHackOsStore } from "@/stores/hackos";

const app = useAppStore();
const isHackOsDui = new URLSearchParams(window.location.search).get("dui") === "hackos";

useShopStore();
const admin = useAdminStore();
useMeetStore();
useTestsStore();
useChatStore();
useCallsStore();
if (!isHackOsDui) useHackOsStore();
const npc = useNpcStore();
const phone = usePhoneStore();

function onKeydown(event: KeyboardEvent) {
    if (event.key !== "Escape") return;
    if (app.view === "hackos") return;
    if (app.view === "meet" || app.view === "test") return;
    if (app.view === "npc") return npc.leave();
    if (app.view === "admin" && admin.previewing) return admin.stopPreview();
    if (app.view !== "none") return app.close();
    phone.close();
}

onMounted(() => {
    if (!isHackOsDui) window.addEventListener("keydown", onKeydown);
});
onBeforeUnmount(() => window.removeEventListener("keydown", onKeydown));
</script>
