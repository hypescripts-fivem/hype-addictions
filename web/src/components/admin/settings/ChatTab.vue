<template>
    <div class="flex flex-col gap-3">
        <SettingsCard title="App" :icon="MessagesSquare" description="Turn HSChat on and set how risky and how long its chats are.">
            <SettingRow label="Enabled" :description="t('admin_help_chat_enabled')">
                <Switch v-model="draft.enabled" />
            </SettingRow>
            <div class="grid grid-cols-3 gap-3">
                <NumberField v-model="draft.vpnMessageRiskPercent" label="Tip-off per message without VPN (%)" :hint="t('admin_help_chat_risk')" :min="0" :max="100" />
                <NumberField v-model="draft.historyLimit" label="Messages kept per chat" :hint="t('admin_help_chat_history')" :min="20" :max="500" />
            </div>
        </SettingsCard>

        <SettingsCard title="Accounts & limits" :icon="UserCog" description="Username length and how many rooms and listings each account may have.">
            <div class="grid grid-cols-3 gap-3">
                <NumberField v-model="draft.usernameMin" label="Username min length" :hint="t('admin_help_chat_username_min')" :min="2" :max="8" />
                <NumberField v-model="draft.usernameMax" label="Username max length" :hint="t('admin_help_chat_username_max')" :min="2" :max="24" />
                <NumberField v-model="draft.maxRoomsPerUser" label="Rooms per account" :hint="t('admin_help_chat_max_rooms')" :min="0" :max="20" />
                <NumberField v-model="draft.maxListings" label="Listings per account" :hint="t('admin_help_chat_max_listings')" :min="0" :max="20" />
                <NumberField v-model="draft.listingHours" label="Listing lasts (hours)" :hint="t('admin_help_chat_listing_hours')" :min="1" :max="720" />
            </div>
        </SettingsCard>

        <SettingsCard title="Referral NPC" :icon="UserRoundSearch" description="The NPC that sells invite codes, and where it stands." :default-open="false">
            <SettingRow label="Sells codes" :description="t('admin_help_chat_ref_enabled')">
                <Switch v-model="draft.referral.enabled" />
            </SettingRow>
            <div class="grid grid-cols-4 gap-3">
                <NumberField v-model="draft.referral.price" label="Code price" :hint="t('admin_help_chat_ref_price')" :min="0" />
                <TextField v-model="draft.referral.account" label="Paid from account" :hint="t('admin_help_chat_ref_account')" />
                <TextField v-model="draft.referral.ped" label="Ped model (empty = none)" :hint="t('admin_help_chat_ref_ped')" />
                <NumberField v-model="draft.referral.codeHours" label="Unused code lasts (hours)" :hint="t('admin_help_chat_ref_hours')" :min="1" :max="720" />
            </div>

            <SettingsGroup title="Locations" :icon="MapPin" :hint="t('admin_help_chat_ref_locations')">
                <div v-for="(point, index) in draft.referral.locations" :key="`l${index}`" class="flex items-end gap-2">
                    <div class="grid flex-1 grid-cols-4 gap-2">
                        <NumberField v-model="point.x" label="X" :step="0.1" />
                        <NumberField v-model="point.y" label="Y" :step="0.1" />
                        <NumberField v-model="point.z" label="Z" :step="0.1" />
                        <NumberField v-model="point.w" label="Heading" />
                    </div>
                    <DeleteButton @click="draft.referral.locations.splice(index, 1)" />
                </div>
                <Button v-if="draft.referral.locations.length < 10" size="sm" variant="outline" class="self-start" @click="addLocation">
                    <MapPin class="size-3.5" /> Add my position
                </Button>
            </SettingsGroup>
        </SettingsCard>

        <SettingsCard title="Fixed rooms" :icon="Pin" :description="t('admin_help_chat_fixed_rooms')" :default-open="false">
            <div v-for="(room, index) in draft.fixedRooms" :key="`r${index}`" class="flex items-end gap-2">
                <div class="grid flex-1 grid-cols-2 gap-2">
                    <TextField v-model="room.id" label="Id" />
                    <TextField v-model="room.name" label="Name" />
                </div>
                <DeleteButton @click="draft.fixedRooms.splice(index, 1)" />
            </div>
            <Button v-if="draft.fixedRooms.length < 10" size="sm" variant="outline" class="self-start" @click="draft.fixedRooms.push({ id: '', name: '' })">
                <Plus class="size-3.5" /> Add room
            </Button>
        </SettingsCard>

        <SettingsCard title="Moderation" :icon="ShieldAlert" :description="t('admin_help_chat_moderation')">
            <template #actions>
                <span class="text-xs text-text-faint">{{ moderation.accounts }} accounts</span>
                <Button size="sm" variant="outline" :disabled="loading" @click="loadModeration"><RefreshCw class="size-3.5" /></Button>
            </template>

            <p v-if="moderationError" class="text-xs text-danger">{{ moderationError }}</p>

            <div class="grid grid-cols-2 gap-4">
                <div class="flex flex-col gap-1">
                    <p class="text-xs font-medium text-text-muted">Rooms</p>
                    <p v-if="!moderation.rooms.length" class="text-xs text-text-faint">No rooms.</p>
                    <div v-for="room in moderation.rooms" :key="room.id" class="flex min-h-9 items-center gap-2 rounded-md border border-border px-2 py-1 text-xs">
                        <Hash class="size-3 text-text-muted" />
                        <span class="truncate font-medium text-text-primary">{{ room.name }}</span>
                        <Lock v-if="room.locked" class="size-3 text-text-muted" />
                        <span class="truncate text-text-faint">{{ room.fixed ? "fixed" : room.owner ? `@${room.owner}` : "" }} · {{ room.members }}</span>
                        <DeleteButton v-if="!room.fixed" compact class="ml-auto" :disabled="loading" @click="remove('room', room.id)" />
                    </div>
                </div>
                <div class="flex flex-col gap-1">
                    <p class="text-xs font-medium text-text-muted">Listings</p>
                    <p v-if="!moderation.listings.length" class="text-xs text-text-faint">No listings.</p>
                    <div v-for="listing in moderation.listings" :key="listing.id" class="flex min-h-9 items-center gap-2 rounded-md border border-border px-2 py-1 text-xs">
                        <span class="truncate font-medium text-text-primary">{{ listing.title }}</span>
                        <span class="truncate text-text-faint">${{ listing.price }} · @{{ listing.seller }}</span>
                        <DeleteButton compact class="ml-auto" :disabled="loading" @click="remove('listing', listing.id)" />
                    </div>
                </div>
            </div>
        </SettingsCard>
    </div>
</template>

<script setup lang="ts">
import DeleteButton from "@/components/admin/DeleteButton.vue";
import { t } from "@/stores/i18n";
import { onMounted, ref, watchEffect } from "vue";
import { Hash, Lock, MapPin, MessagesSquare, Pin, Plus, RefreshCw, ShieldAlert, UserCog, UserRoundSearch } from "@lucide/vue";
import { Button, Switch } from "@vezironi/veyra-ui";
import SettingRow from "@/components/SettingRow.vue";
import SettingsCard from "@/components/admin/SettingsCard.vue";
import SettingsGroup from "@/components/admin/SettingsGroup.vue";
import NumberField from "@/components/admin/NumberField.vue";
import TextField from "@/components/admin/TextField.vue";
import { asList, fetchNui } from "@/utils/nui";

const props = defineProps<{ draft: any }>();

watchEffect(() => {
    if (!props.draft.referral || Array.isArray(props.draft.referral)) {
        props.draft.referral = { enabled: true, price: 500, account: "cash", ped: "", codeHours: 72, locations: [] };
    }
    if (!Array.isArray(props.draft.referral.locations)) props.draft.referral.locations = [];
    if (!Array.isArray(props.draft.fixedRooms)) props.draft.fixedRooms = [];
});

async function addLocation() {
    const response = await fetchNui<{ x: number; y: number; z: number; w: number }>("admin:my-position", {}, { x: -1168.9, y: -1571.6, z: 4.66, w: 125 });
    if (!response.success || !response.data) return;
    const { x, y, z, w } = response.data;
    props.draft.referral.locations.push({ x: Math.round(x * 10) / 10, y: Math.round(y * 10) / 10, z: Math.round(z * 10) / 10, w: Math.round(w) });
}

interface Moderation {
    rooms: { id: number; name: string; owner: string | false; members: number; locked: boolean; fixed: boolean }[];
    listings: { id: number; title: string; price: number; seller: string }[];
    accounts: number;
}

const moderation = ref<Moderation>({ rooms: [], listings: [], accounts: 0 });
const moderationError = ref<string | null>(null);
const loading = ref(false);

async function loadModeration() {
    loading.value = true;
    const response = await fetchNui<Moderation>("admin:chat-list", {}, {
        rooms: [
            { id: 1, name: "market", owner: false, members: 42, locked: false, fixed: true },
            { id: 2, name: "eastside", owner: "ghost", members: 8, locked: true, fixed: false },
        ],
        listings: [{ id: 1, title: "10x Joint, fresh", price: 900, seller: "smokey" }],
        accounts: 42,
    });
    loading.value = false;

    if (!response.success || !response.data) {
        moderationError.value = response.error ?? "Could not load.";
        return;
    }
    moderationError.value = null;
    moderation.value = {
        rooms: asList(response.data.rooms),
        listings: asList(response.data.listings),
        accounts: response.data.accounts ?? 0,
    };
}

async function remove(kind: "room" | "listing", id: number) {
    loading.value = true;
    const response = await fetchNui("admin:chat-delete", { kind, id }, {});
    loading.value = false;
    if (!response.success) {
        moderationError.value = response.error ?? "Could not delete.";
        return;
    }
    await loadModeration();
}

onMounted(loadModeration);
</script>
