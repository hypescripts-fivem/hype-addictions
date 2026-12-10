import { LayoutDashboard, Settings, Users } from "@lucide/vue";
import type { PanelSection } from "@/components/PanelSidebar.vue";
import type { AdminSection } from "@/stores/admin";

export const sections: PanelSection<AdminSection>[] = [
    { value: "overview", label: "Overview", description: "Addiction statistics across the server.", icon: LayoutDashboard },
    { value: "players", label: "Players", description: "View and change players' addictions.", icon: Users },
    { value: "settings", label: "Settings", description: "Every rule of the script, applied instantly.", icon: Settings },
];
