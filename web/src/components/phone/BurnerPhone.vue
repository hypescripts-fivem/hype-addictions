<template>
    <div class="phone-root fixed bottom-6 right-8 select-none font-sans" :style="{ zoom: scale }">
        <span class="side side-vol" aria-hidden="true" />
        <span class="side side-action" aria-hidden="true" />
        <span class="side side-power" aria-hidden="true" />

        <div class="shell" aria-hidden="true">
            <div class="glass">
                <span class="cam" />
                <span class="sensor" />
                <span class="earpiece" />
                <span class="led" :class="{ on: unreadTotal > 0 }" />
            </div>
        </div>

        <div class="screen" :style="{ background: wallpaperCss(phone.wallpaper) }">
            <div class="status">
                <span class="font-semibold">{{ clock }}</span>
                <span class="ml-1 truncate opacity-70">{{ phone.brand }}</span>
                <div class="ml-auto flex items-center gap-1">
                    <MessageCircle v-if="unreadTotal" class="size-3" />
                    <KeyRound v-if="phone.vpn" class="size-3" />
                    <span v-if="!phone.sim" class="flex items-center gap-0.5">
                        <span class="relative">
                            <SignalZero class="size-3 opacity-50" />
                            <X class="absolute -right-1 -bottom-1 size-2 text-[#f28b82]" />
                        </span>
                        <span class="text-[8px] opacity-80">No SIM</span>
                    </span>
                    <span v-else class="flex items-center gap-0.5" :title="`${phone.signal}/4`">
                        <component :is="signalIcon" class="size-3" :class="{ 'opacity-50': phone.signal === 0 }" />
                        <span v-if="phone.signal === 0" class="text-[8px] opacity-80">No service</span>
                    </span>
                    <Wifi class="size-3" />
                    <span class="flex items-center gap-0.5">
                        <component :is="batteryIcon" class="size-3.5" :class="{ 'text-[#f28b82]': phone.battery <= 15 }" />
                        <span class="text-[9px]">{{ Math.round(phone.battery) }}%</span>
                    </span>
                </div>
            </div>

            <Transition name="heads-up">
                <button v-if="banner" :key="banner.at" type="button" class="heads-up" @click="openBanner">
                    <ContactAvatar class="small" :id="banner.dealer" :name="banner.name" />
                    <span class="min-w-0 flex-1 text-left leading-tight">
                        <span class="flex items-center gap-1 text-[10px] font-semibold">
                            <MessageCircle class="size-2.5 opacity-70" /> {{ banner.name }}
                            <span class="ml-auto text-[8px] font-normal opacity-60">now</span>
                        </span>
                        <span class="line-clamp-2 block text-[10px] opacity-85">{{ banner.text }}</span>
                    </span>
                </button>
            </Transition>

            <PhoneSetup v-if="gate === 'setup'" v-show="app !== 'call'" ref="setupEl" />
            <LockScreen v-else-if="gate === 'lock'" v-show="app !== 'call'" ref="lockEl" :clock="clock" :date="date" />

            <div v-if="app === 'home' && !gate" class="home">
                <div class="mt-6 text-center">
                    <p class="text-[44px] font-light leading-none tracking-tight">{{ clock }}</p>
                    <p class="mt-1 text-[11px] opacity-80">{{ date }}</p>
                    <p v-if="phone.profile.name" class="mt-2 flex items-center justify-center gap-1.5 text-[10px] opacity-90">
                        <span class="avatar tiny" :style="{ background: phone.profile.color ?? '#5f6368' }">{{ phone.profile.name.charAt(0) }}</span>
                        {{ phone.profile.name }}
                    </p>
                </div>

                <div class="mt-auto grid grid-cols-4 gap-y-3 px-3 pb-4">
                    <button type="button" class="app-icon" @click="openApp('messages')">
                        <span class="icon bg-[#34a853]">
                            <MessageCircle class="size-5" />
                            <span v-if="unreadTotal" class="badge">{{ unreadTotal }}</span>
                        </span>
                        <span class="label">Messages</span>
                    </button>
                    <button type="button" class="app-icon" @click="openApp('contacts')">
                        <span class="icon bg-[#34a853]"><Phone class="size-5" /></span>
                        <span class="label">Phone</span>
                    </button>
                    <button type="button" class="app-icon" @click="openApp('maps')">
                        <span class="icon bg-[#ea4335]">
                            <MapPin class="size-5" />
                            <span v-if="phone.gps" class="badge">1</span>
                        </span>
                        <span class="label">Maps</span>
                    </button>
                    <button type="button" class="app-icon" @click="openApp('vpn')">
                        <span class="icon" :class="phone.vpn ? 'bg-[#0f9d58]' : 'bg-[#5f6368]'"><ShieldCheck class="size-5" /></span>
                        <span class="label">VPN</span>
                    </button>
                    <button type="button" class="app-icon" @click="openApp('wallet')">
                        <span class="icon bg-[#f9ab00]"><Wallet class="size-5" /></span>
                        <span class="label">Wallet</span>
                    </button>
                    <button type="button" class="app-icon" @click="openApp('hschat')">
                        <span class="icon hschat">
                            <MessagesSquare class="size-5" />
                            <span v-if="chat.unreadTotal" class="badge">{{ chat.unreadTotal }}</span>
                        </span>
                        <span class="label">HSChat</span>
                    </button>
                    <button type="button" class="app-icon" @click="openApp('settings')">
                        <span class="icon bg-[#5f6368]"><Settings class="size-5" /></span>
                        <span class="label">Settings</span>
                    </button>
                </div>
            </div>

            <div v-else-if="app === 'messages'" class="app">
                <header class="app-bar">
                    <button type="button" class="bar-btn" aria-label="Back" @click="back"><ArrowLeft class="size-4" /></button>
                    <h2>Messages</h2>
                    <button type="button" class="bar-btn ml-auto" aria-label="New message" @click="openCompose"><Plus class="size-4" /></button>
                </header>
                <div class="scroll">
                    <div v-if="!phone.sim" class="sim-banner">
                        <SimCardIcon class="size-4 flex-none" />
                        <span>No SIM card. You can read messages but not send any.</span>
                    </div>
                    <div v-if="!conversations.length" class="empty">
                        <p>No conversations</p>
                        <button type="button" class="text-btn mt-2" @click="openCompose">New message</button>
                    </div>
                    <button
                        v-for="contact in conversations"
                        :key="contact.id"
                        type="button"
                        class="list-row"
                        @click="openChat(contact.id)"
                    >
                        <ContactAvatar :id="contact.id" :name="contact.name" />
                        <span class="min-w-0 flex-1 text-left">
                            <span class="flex items-center gap-1.5 text-[12px] font-semibold" :class="{ 'opacity-50': contact.kind === 'dealer' && contact.blocked }">
                                <span class="truncate">{{ contact.name }}</span>
                                <span v-if="contact.kind === 'dealer' && contact.rating" class="stars"><Star class="size-2.5" /> {{ contact.rating.score.toFixed(1) }}</span>
                            </span>
                            <span v-if="contact.kind === 'dealer' && phone.typingDealers[contact.id]" class="block truncate text-[10px] font-medium text-[#81c995]">typing…</span>
                            <span v-else class="block truncate text-[10px] opacity-60">{{ lastText(contact.id) }}</span>
                        </span>
                        <span v-if="contact.unread" class="count">{{ contact.unread }}</span>
                        <Ban v-else-if="contact.kind === 'dealer' && contact.blocked" class="size-3.5 opacity-50" />
                    </button>
                </div>
            </div>

            <div v-else-if="app === 'compose'" class="app">
                <header class="app-bar">
                    <button type="button" class="bar-btn" aria-label="Back" @click="back"><ArrowLeft class="size-4" /></button>
                    <h2>New message</h2>
                </header>
                <form class="composer" @submit.prevent="startConversation">
                    <span class="flex-none pl-1 text-[10px] opacity-60">To</span>
                    <input
                        :value="toNumber"
                        class="field flex-1"
                        inputmode="numeric"
                        maxlength="8"
                        placeholder="555-0142"
                        @input="toNumber = numberInput($event); composeError = ''"
                        @focus="typing(true)"
                        @blur="typing(false)"
                    />
                    <button type="submit" class="send" :disabled="onlyDigits(toNumber).length !== 7 || resolving" aria-label="Start">
                        <ArrowRight class="size-3.5" />
                    </button>
                </form>
                <p v-if="composeError" class="form-error px-3">{{ composeError }}</p>
                <p class="section-label">Contacts</p>
                <div class="scroll">
                    <p v-if="!composeList.length" class="empty">{{ savedContacts.length ? "No match" : "No contacts" }}</p>
                    <button v-for="entry in composeList" :key="entry.id" type="button" class="list-row" @click="openChat(entry.id)">
                        <ContactAvatar class="small" :id="entry.id" :name="entry.name" />
                        <span class="min-w-0 flex-1 text-left leading-tight">
                            <span class="block truncate text-[12px] font-medium">{{ entry.name }}</span>
                            <span class="block truncate whitespace-nowrap text-[9px] opacity-60">{{ entry.number }}</span>
                        </span>
                    </button>
                </div>
            </div>

            <div v-else-if="app === 'contacts'" class="app">
                <header class="app-bar">
                    <button type="button" class="bar-btn" aria-label="Back" @click="back"><ArrowLeft class="size-4" /></button>
                    <h2>{{ { keypad: "Keypad", contacts: "Contacts", recents: "Recents" }[phoneTab] }}</h2>
                    <template v-if="phoneTab === 'contacts'">
                        <button
                            v-if="savedContacts.length"
                            type="button"
                            class="bar-btn ml-auto"
                            :aria-label="editContacts ? 'Done' : 'Edit contacts'"
                            @click="toggleEditContacts"
                        >
                            <Check v-if="editContacts" class="size-4 text-[#81c995]" />
                            <Pencil v-else class="size-3.5 opacity-80" />
                        </button>
                        <button
                            v-if="!editContacts"
                            type="button"
                            class="bar-btn"
                            :class="{ 'ml-auto': !savedContacts.length }"
                            aria-label="Add contact"
                            @click="openForm()"
                        >
                            <UserPlus class="size-4" />
                        </button>
                    </template>
                </header>

                <div v-if="phoneTab === 'keypad'" class="flex flex-1 flex-col px-4 pb-2">
                    <div class="dial-display">
                        <p class="truncate text-[22px] font-light tracking-wider">{{ dialed || "&nbsp;" }}</p>
                        <p class="h-3 text-[10px] text-[#81c995]">{{ dialMatch?.name ?? "" }}</p>
                    </div>
                    <div class="grid flex-1 grid-cols-3 content-center gap-x-3 gap-y-2">
                        <button v-for="key in keypadKeys" :key="key.digit" type="button" class="dial-key" @click="press(key.digit)">
                            <span class="text-[17px] leading-none">{{ key.digit }}</span>
                            <span class="h-2 text-[7px] tracking-widest opacity-50">{{ key.letters }}</span>
                        </button>
                    </div>
                    <div class="mt-1 grid grid-cols-3 items-center">
                        <span />
                        <button type="button" class="dial-call mx-auto" :disabled="!dialed" aria-label="Call" @click="dial"><Phone class="size-5" /></button>
                        <button v-if="dialed" type="button" class="bar-btn mx-auto" aria-label="Delete" @click="dialed = dialed.slice(0, -1)">
                            <Delete class="size-4 opacity-70" />
                        </button>
                    </div>
                </div>

                <div v-else-if="phoneTab === 'recents'" class="scroll">
                    <p v-if="!phone.recents.length" class="empty">No recent calls</p>
                    <button v-for="entry in phone.recents" :key="entry.id" type="button" class="list-row" @click="callRecent(entry)">
                        <ContactAvatar class="small" :id="entry.dealer ?? savedByNumber(entry.number)?.id ?? entry.number" :name="recentName(entry)" />
                        <span class="min-w-0 flex-1 text-left leading-tight">
                            <span class="block truncate text-[12px] font-medium" :class="{ 'text-[#f28b82]': entry.outcome === 'unknown' || entry.outcome === 'missed' }">
                                {{ recentName(entry) }}
                            </span>
                            <span class="flex min-w-0 items-center gap-1 whitespace-nowrap text-[9px] opacity-60">
                                <PhoneMissed v-if="entry.outcome === 'missed' || entry.outcome === 'declined'" class="size-2.5 text-[#f28b82]" />
                                <PhoneIncoming v-else-if="entry.outcome === 'in_answered'" class="size-2.5" />
                                <PhoneOff v-else-if="entry.outcome === 'unknown'" class="size-2.5" />
                                <PhoneOutgoing v-else class="size-2.5" />
                                <span class="truncate">{{ recentText(entry) }}</span>
                            </span>
                        </span>
                        <span class="flex-none whitespace-nowrap text-[9px] opacity-50">{{ callTime(entry.at) }}</span>
                    </button>
                </div>

                <div v-else class="scroll">
                    <div v-if="contactsError" class="sim-banner">
                        <span class="min-w-0 flex-1 truncate">{{ contactsError }}</span>
                        <button type="button" class="flex-none" aria-label="Dismiss" @click="contactsError = ''"><X class="size-3" /></button>
                    </div>
                    <div v-if="!savedContacts.length" class="empty">
                        <p>No contacts</p>
                        <button type="button" class="text-btn mt-2" @click="openForm()">Add contact</button>
                    </div>
                    <div v-for="contact in savedContacts" :key="contact.id" class="list-row">
                        <button
                            type="button"
                            class="flex min-w-0 flex-1 items-center gap-2"
                            @click="editContacts ? openForm({ name: contact.name, number: contact.number, edit: true }) : openChat(contact.id)"
                        >
                            <ContactAvatar :id="contact.id" :name="contact.name" />
                            <span class="min-w-0 flex-1 text-left leading-tight">
                                <span class="flex min-w-0 items-center gap-1.5 text-[12px] font-medium">
                                    <span class="truncate">{{ contact.name }}</span>
                                    <span v-if="contact.kind === 'dealer' && contact.rating" class="stars"><Star class="size-2.5" /> {{ contact.rating.score.toFixed(1) }}</span>
                                </span>
                                <span class="block truncate whitespace-nowrap text-[9px] opacity-60">
                                    {{ [contact.number, contact.area].filter(Boolean).join(" · ") }}
                                </span>
                            </span>
                        </button>
                        <template v-if="editContacts">
                            <button v-if="confirmDelete === contact.id" type="button" class="danger-pill" @click="removeContact(contact)">Delete</button>
                            <button v-else type="button" class="bar-btn" :aria-label="`Delete ${contact.name}`" @click="removeContact(contact)">
                                <Trash2 class="size-3.5 text-[#f28b82]" />
                            </button>
                        </template>
                        <template v-else>
                            <button type="button" class="bar-btn" :aria-label="`Call ${contact.name}`" @click="ringContact(contact)">
                                <Phone class="size-3.5 text-[#81c995]" />
                            </button>
                            <button type="button" class="bar-btn" :aria-label="`Message ${contact.name}`" @click="openChat(contact.id)">
                                <MessageSquare class="size-3.5 opacity-60" />
                            </button>
                        </template>
                    </div>
                </div>

                <nav class="phone-tabs">
                    <button v-for="entry in phoneTabs" :key="entry.id" type="button" :class="['phone-tab', { on: phoneTab === entry.id }]" @click="selectPhoneTab(entry.id)">
                        <component :is="entry.icon" class="size-4" />
                        <span>{{ entry.label }}</span>
                    </button>
                </nav>
            </div>

            <div v-else-if="app === 'call' && call" class="app call-screen">
                <div class="flex flex-1 flex-col items-center pt-12 text-center">
                    <p class="text-[10px] uppercase tracking-widest opacity-60">
                        {{ call.state === "active" ? "On call" : call.state === "ended" ? "Call ended" : call.role === "in" ? "Incoming call" : "Calling" }}
                    </p>
                    <ContactAvatar
                        class="huge mt-4"
                        :class="{ ringing: call.state === 'ringing' }"
                        :id="callContact?.id ?? call.dealer ?? call.number"
                        :name="callContact?.name ?? ''"
                    />
                    <p class="mt-3 text-[16px] font-semibold">{{ callContact?.name ?? call.number }}</p>
                    <p v-if="callContact?.number" class="text-[10px] opacity-60">{{ callContact.number }}</p>
                    <p class="call-status">
                        <span class="opacity-70">{{ call.state === "active" ? callClock : call.text }}</span>
                        <span v-if="call.state === 'active' && call.held" class="hold-badge">
                            <Pause class="size-2.5" /> {{ call.heldByMe ? "On hold" : "Held" }}
                        </span>
                    </p>
                </div>

                <div v-if="call.role === 'in' && call.state === 'ringing'" class="flex justify-center gap-12 pb-10">
                    <button type="button" class="hang-up" aria-label="Decline" @click="calls.decline()"><PhoneOff class="size-5" /></button>
                    <button type="button" class="answer" aria-label="Answer" @click="calls.answer()"><Phone class="size-5" /></button>
                </div>
                <template v-else>
                    <div v-if="call.state === 'active'" class="call-options">
                        <button
                            type="button"
                            :class="['call-option', { on: call.muted }]"
                            :disabled="call.held"
                            aria-label="Mute"
                            @click="calls.toggleMute()"
                        >
                            <span class="call-option-icon"><MicOff v-if="call.muted" class="size-4" /><Mic v-else class="size-4" /></span>
                            <span>{{ call.muted ? "Unmute" : "Mute" }}</span>
                        </button>
                        <button
                            type="button"
                            :class="['call-option', { on: call.held }]"
                            :disabled="call.held && !call.heldByMe"
                            aria-label="Hold"
                            @click="calls.toggleHold()"
                        >
                            <span class="call-option-icon"><Play v-if="call.held && call.heldByMe" class="size-4" /><Pause v-else class="size-4" /></span>
                            <span>{{ call.held && call.heldByMe ? "Resume" : "Hold" }}</span>
                        </button>
                        <button type="button" :class="['call-option', { on: call.speaker }]" aria-label="Speaker" @click="calls.toggleSpeaker()">
                            <span class="call-option-icon"><Volume2 class="size-4" /></span>
                            <span>Speaker</span>
                        </button>
                    </div>
                    <div class="flex justify-center pb-10">
                        <button type="button" class="hang-up" aria-label="Hang up" :disabled="call.state === 'ended'" @click="calls.hangUp()">
                            <PhoneOff class="size-5" />
                        </button>
                    </div>
                </template>
            </div>

            <div v-else-if="app === 'maps' || app === 'vpn' || app === 'wallet' || app === 'settings'" class="app">
                <header class="app-bar">
                    <button type="button" class="bar-btn" aria-label="Back" @click="back"><ArrowLeft class="size-4" /></button>
                    <h2>{{ { maps: "Maps", vpn: "VPN", wallet: "Wallet", settings: "Settings" }[app] }}</h2>
                </header>
                <MapsApp v-if="app === 'maps'" />
                <VpnApp v-else-if="app === 'vpn'" />
                <WalletApp v-else-if="app === 'wallet'" />
                <SettingsApp v-else ref="settingsEl" />
            </div>

            <div v-else-if="app === 'hschat'" class="app">
                <HsChatApp ref="hsChat" @back="openApp('home')" @maps="openApp('maps')" />
            </div>

            <div v-else-if="app === 'chat'" class="app">
                <header class="app-bar">
                    <button type="button" class="bar-btn" aria-label="Back" @click="back"><ArrowLeft class="size-4" /></button>
                    <ContactAvatar class="small" :id="active ?? ''" :name="contact?.name ?? ''" />
                    <div class="min-w-0 flex-1 leading-tight">
                        <h2 class="truncate">{{ contact?.name }}</h2>
                        <p v-if="!smsChat && (contact?.rating || contact?.area)" class="flex items-center gap-1 whitespace-nowrap text-[9px] opacity-60">
                            <template v-if="contact?.rating"><Star class="size-2.5 text-[#fdd663]" /> {{ contact.rating.score.toFixed(1) }}</template>
                            <template v-if="contact?.area"> · {{ contact.area }}</template>
                        </p>
                        <p v-else-if="smsChat && contact && contact.name !== contact.number" class="truncate text-[9px] opacity-60">{{ contact.number }}</p>
                    </div>
                    <button
                        v-if="contact && !contact.saved"
                        type="button"
                        class="bar-btn"
                        aria-label="Save contact"
                        @click="openForm({ name: isNumberName(contact.name) ? '' : contact.name, number: contact.number })"
                    >
                        <UserPlus class="size-3.5" />
                    </button>
                    <button v-if="contact" type="button" class="bar-btn" aria-label="Call" @click="ringContact(contact)">
                        <Phone class="size-3.5 text-[#81c995]" />
                    </button>
                </header>

                <div ref="messagesEl" class="scroll chat">
                    <div v-for="(message, index) in thread" :key="index" :class="['bubble', message.from === 'me' ? 'me' : 'them']">
                        {{ message.text }}
                        <MessageTicks v-if="message.from === 'me'" :status="message.status ?? 'read'" />
                    </div>
                    <div v-if="active && !smsChat && phone.typingDealers[active]" class="bubble them typing" aria-label="Typing">
                        <span /><span /><span />
                    </div>
                </div>

                <div v-if="!smsChat && contact?.canRate" class="rate">
                    <span class="text-[10px] opacity-80">How was {{ contact.name }}?</span>
                    <div class="flex gap-0.5">
                        <button
                            v-for="value in 5"
                            :key="value"
                            type="button"
                            :aria-label="`${value} stars`"
                            @mouseenter="hoverStars = value"
                            @mouseleave="hoverStars = 0"
                            @click="rate(value)"
                        >
                            <Star class="size-4" :class="value <= hoverStars ? 'fill-[#fdd663] text-[#fdd663]' : 'opacity-60'" />
                        </button>
                    </div>
                </div>

                <div v-if="replyList.length" class="chips">
                    <button v-for="(reply, index) in replyList" :key="reply.id + index" type="button" class="chip" @click="chooseReply(reply)">
                        {{ reply.text }}
                    </button>
                </div>

                <form class="composer" @submit.prevent="send">
                    <input
                        ref="inputEl"
                        v-model="draft"
                        class="field flex-1"
                        maxlength="120"
                        :placeholder="!phone.sim ? 'No SIM card' : phone.signal === 0 ? 'No service' : 'Text message'"
                        @focus="typing(true)"
                        @blur="typing(false)"
                    />
                    <button type="submit" class="send" :disabled="!canSend" aria-label="Send"><SendHorizontal class="size-3.5" /></button>
                </form>
            </div>

            <div v-if="form" class="sheet">
                <header class="app-bar">
                    <button type="button" class="bar-btn" aria-label="Cancel" @click="closeForm"><X class="size-4" /></button>
                    <h2 class="truncate">{{ form.edit ? "Edit contact" : "New contact" }}</h2>
                    <button type="button" class="text-btn ml-auto" :disabled="form.busy" @click="saveForm">Save</button>
                </header>
                <form class="flex flex-col gap-1 px-3 pt-4" @submit.prevent="saveForm">
                    <ContactAvatar class="huge mx-auto mb-3" :id="formId" :name="form.name.trim()" />
                    <label class="form-label" for="phone-contact-name">Name</label>
                    <input
                        id="phone-contact-name"
                        v-model="form.name"
                        class="field"
                        maxlength="24"
                        placeholder="Name"
                        @input="form.error = ''"
                        @focus="typing(true)"
                        @blur="typing(false)"
                    />
                    <label class="form-label mt-1.5" for="phone-contact-number">Number</label>
                    <input
                        id="phone-contact-number"
                        :value="form.number"
                        class="field"
                        :class="{ 'opacity-60': form.lockNumber }"
                        inputmode="numeric"
                        maxlength="8"
                        placeholder="555-0142"
                        :readonly="form.lockNumber"
                        @input="form.number = numberInput($event); form.error = ''"
                        @focus="typing(true)"
                        @blur="typing(false)"
                    />
                    <p class="form-error mt-1">{{ form.error }}</p>
                    <button type="submit" class="hidden" tabindex="-1" aria-hidden="true" />
                </form>
            </div>
        </div>

        <div class="keys">
            <button type="button" class="hw hw-side" aria-label="Menu" @click="menuKey"><Menu class="size-3" /></button>
            <button type="button" class="hw hw-home" aria-label="Home" @click="goHome"><span class="home-bar" :class="{ on: unreadTotal > 0 }" /></button>
            <button type="button" class="hw hw-side" aria-label="Back" @click="back"><Undo2 class="size-3" /></button>
        </div>
    </div>
</template>

<script setup lang="ts">
import { computed, nextTick, onBeforeUnmount, ref, watch } from "vue";
import {
    ArrowLeft, ArrowRight, Ban, BatteryFull, BatteryLow, BatteryMedium, BatteryWarning, Check, KeyRound, Settings, CardSim as SimCardIcon, MapPin, MessageCircle, MessageSquare, MessagesSquare, Mic, MicOff, Pause, Pencil, Play, Plus, Phone, PhoneIncoming, PhoneMissed, PhoneOff, PhoneOutgoing, SendHorizontal, Volume2, ShieldCheck, Star, Delete, Grid3x3, Clock,
    Signal, SignalHigh, SignalLow, SignalMedium, SignalZero, Trash2, UserPlus, UserRound, Wallet, Wifi, X, Menu, Undo2,
} from "@lucide/vue";
import MapsApp from "@/components/phone/apps/MapsApp.vue";
import VpnApp from "@/components/phone/apps/VpnApp.vue";
import WalletApp from "@/components/phone/apps/WalletApp.vue";
import SettingsApp from "@/components/phone/apps/SettingsApp.vue";
import HsChatApp from "@/components/phone/apps/HsChatApp.vue";
import MessageTicks from "@/components/phone/MessageTicks.vue";
import ContactAvatar from "@/components/phone/ContactAvatar.vue";
import PhoneSetup from "@/components/phone/PhoneSetup.vue";
import LockScreen from "@/components/phone/LockScreen.vue";
import { wallpaperCss } from "@/components/phone/wallpapers";
import { useCallsStore } from "@/stores/calls";
import { playKeyTone } from "@/utils/dtmf";
import { useChatStore } from "@/stores/chat";
import { formatNumber, isNumberName, isSms, onlyDigits, typedNumber, usePhoneStore, type Contact, type RecentCall, type Reply } from "@/stores/phone";

type App = "home" | "messages" | "compose" | "contacts" | "chat" | "maps" | "vpn" | "wallet" | "settings" | "hschat" | "call";

const phone = usePhoneStore();
const chat = useChatStore();
const hsChat = ref<InstanceType<typeof HsChatApp> | null>(null);
const setupEl = ref<InstanceType<typeof PhoneSetup> | null>(null);
const lockEl = ref<InstanceType<typeof LockScreen> | null>(null);
const settingsEl = ref<InstanceType<typeof SettingsApp> | null>(null);

const gate = computed<"setup" | "lock" | null>(() => (!phone.setupDone ? "setup" : phone.locked ? "lock" : null));

const app = ref<App>("home");
const from = ref<App>("messages");
const active = ref<string | null>(null);
const pending = ref<Reply | null>(null);
const draft = ref("");
const messagesEl = ref<HTMLElement | null>(null);
const inputEl = ref<HTMLInputElement | null>(null);

const scale = ref(1.35);
function fitScale() {
    scale.value = Math.max(1, Math.min(1.45, (window.innerHeight - 60) / 527));
}
fitScale();
window.addEventListener("resize", fitScale);

const now = ref(new Date());
const timer = setInterval(() => { now.value = new Date(); }, 15000);
onBeforeUnmount(() => {
    clearInterval(timer);
    window.removeEventListener("resize", fitScale);
    phone.setTyping(false);
});

const clock = computed(() => `${String(now.value.getHours()).padStart(2, "0")}:${String(now.value.getMinutes()).padStart(2, "0")}`);
const date = computed(() => now.value.toLocaleDateString(undefined, { weekday: "long", day: "numeric", month: "long" }));

const contact = computed(() => phone.contacts.find((entry) => entry.id === active.value));
const smsChat = computed(() => isSms(active.value) || contact.value?.kind === "player");
const thread = computed(() => (active.value ? phone.threads[active.value] ?? [] : []));
const replyList = computed(() => (active.value && !smsChat.value ? phone.replies[active.value] ?? [] : []));

const conversations = computed(() => phone.contacts
    .filter((entry) => entry.last !== "" || entry.unread > 0)
    .sort((a, b) => (b.lastAt ?? 0) - (a.lastAt ?? 0)));

const savedContacts = computed(() => phone.contacts
    .filter((entry) => entry.saved)
    .sort((a, b) => a.name.localeCompare(b.name)));

function savedByNumber(number?: string) {
    const digits = onlyDigits(number);
    return digits ? phone.contacts.find((entry) => entry.saved && onlyDigits(entry.number) === digits) : undefined;
}

function numberInput(event: Event) {
    const input = event.target as HTMLInputElement;
    const value = typedNumber(input.value);
    input.value = value;
    return value;
}
const unreadTotal = computed(() => phone.contacts.reduce((sum, entry) => sum + (entry.unread || 0), 0));

const signalIcon = computed(() => [SignalZero, SignalLow, SignalMedium, SignalHigh, Signal][Math.max(0, Math.min(4, phone.signal))]);

const batteryIcon = computed(() => {
    if (phone.battery <= 15) return BatteryWarning;
    if (phone.battery <= 40) return BatteryLow;
    if (phone.battery <= 75) return BatteryMedium;
    return BatteryFull;
});

const canSend = computed(() => {
    if (!phone.sim || phone.signal === 0) return false;
    if (!draft.value.trim()) return false;
    const reply = pending.value;
    if (reply?.slot && draft.value.trim() === reply.text.replace("___", "").trim()) return false;
    return true;
});

function lastText(id: string) {
    const list = phone.threads[id] ?? [];
    if (list.length) return list[list.length - 1].text;
    return phone.contacts.find((entry) => entry.id === id)?.last ?? "";
}

function typing(on: boolean) {
    phone.setTyping(on);
}

function scrollDown() {
    nextTick(() => {
        if (messagesEl.value) messagesEl.value.scrollTop = messagesEl.value.scrollHeight;
    });
}

type PhoneTab = "keypad" | "contacts" | "recents";
const phoneTab = ref<PhoneTab>("contacts");
const phoneTabs = [
    { id: "keypad" as PhoneTab, label: "Keypad", icon: Grid3x3 },
    { id: "contacts" as PhoneTab, label: "Contacts", icon: UserRound },
    { id: "recents" as PhoneTab, label: "Recents", icon: Clock },
];

function selectPhoneTab(next: PhoneTab) {
    phoneTab.value = next;
    editContacts.value = false;
    confirmDelete.value = null;
    if (next === "recents") phone.loadRecents();
}

const editContacts = ref(false);
const confirmDelete = ref<string | null>(null);
const contactsError = ref("");

function toggleEditContacts() {
    editContacts.value = !editContacts.value;
    confirmDelete.value = null;
    contactsError.value = "";
}

async function removeContact(entry: Contact) {
    if (confirmDelete.value !== entry.id) {
        confirmDelete.value = entry.id;
        return;
    }
    confirmDelete.value = null;
    const error = await phone.deleteContact(entry.number);
    contactsError.value = error ?? "";
    if (!savedContacts.value.length) editContacts.value = false;
}

const form = ref<{ name: string; number: string; edit: boolean; lockNumber: boolean; error: string; busy: boolean } | null>(null);
const formId = computed(() => {
    const digits = onlyDigits(form.value?.number);
    return phone.contacts.find((entry) => digits && onlyDigits(entry.number) === digits)?.id ?? `sms:${digits}`;
});

function openForm(init?: { name?: string; number?: string; edit?: boolean }) {
    const number = typedNumber(init?.number ?? "");
    form.value = { name: init?.name ?? "", number, edit: init?.edit === true, lockNumber: number !== "", error: "", busy: false };
    confirmDelete.value = null;
}

function closeForm() {
    form.value = null;
    phone.setTyping(false);
}

async function saveForm() {
    const current = form.value;
    if (!current || current.busy) return;
    const name = current.name.trim();
    const digits = onlyDigits(current.number);
    if (!name) return void (current.error = "Enter a name.");
    if (name.length > 24) return void (current.error = "The name is too long.");
    if (digits.length !== 7) return void (current.error = "The number has 7 digits.");

    current.busy = true;
    const result = await phone.saveContact(name, formatNumber(digits));
    if (form.value !== current) return;
    current.busy = false;
    if (result.error) current.error = result.error;
    else closeForm();
}

const toNumber = ref("");
const composeError = ref("");
const resolving = ref(false);
const composeList = computed(() => {
    const digits = onlyDigits(toNumber.value);
    return savedContacts.value.filter((entry) => !digits || onlyDigits(entry.number).includes(digits));
});

function openCompose() {
    openApp("compose");
    toNumber.value = "";
    composeError.value = "";
}

async function startConversation() {
    const digits = onlyDigits(toNumber.value);
    if (digits.length !== 7 || resolving.value) return;
    if (digits === onlyDigits(phone.sim)) return void (composeError.value = "That is this phone's own number.");
    resolving.value = true;
    composeError.value = "";
    const result = await phone.resolve(formatNumber(digits));
    resolving.value = false;
    if (app.value !== "compose") return;
    if (result.error || !result.id) composeError.value = result.error ?? "That number is not available.";
    else openChat(result.id);
}

const dialed = ref("");
const keypadKeys = [
    { digit: "1", letters: "" }, { digit: "2", letters: "ABC" }, { digit: "3", letters: "DEF" },
    { digit: "4", letters: "GHI" }, { digit: "5", letters: "JKL" }, { digit: "6", letters: "MNO" },
    { digit: "7", letters: "PQRS" }, { digit: "8", letters: "TUV" }, { digit: "9", letters: "WXYZ" },
    { digit: "*", letters: "" }, { digit: "0", letters: "+" }, { digit: "#", letters: "" },
];
const dialMatch = computed(() => savedByNumber(dialed.value));

function press(digit: string) {
    playKeyTone(digit);
    if (dialed.value.length >= 15) return;
    dialed.value += digit;
    if (/^\d{3}$/.test(dialed.value) && digit !== "*" && digit !== "#") dialed.value += "-";
}

function dial() {
    const number = dialed.value.replace(/-$/, "");
    if (!onlyDigits(number)) return;
    if (dialMatch.value?.kind === "dealer") startCall({ dealer: dialMatch.value.id });
    else startCall({ number });
    dialed.value = "";
}

function callRecent(entry: RecentCall) {
    if (entry.dealer) startCall({ dealer: entry.dealer });
    else startCall({ number: entry.number });
}

function callTime(at: number) {
    const date = new Date(at * 1000);
    const today = new Date();
    if (date.toDateString() === today.toDateString()) {
        return `${String(date.getHours()).padStart(2, "0")}:${String(date.getMinutes()).padStart(2, "0")}`;
    }
    return date.toLocaleDateString(undefined, { day: "numeric", month: "short" });
}

const calls = useCallsStore();
const call = computed(() => calls.current);
const callContact = computed(() => {
    const current = call.value;
    if (!current) return undefined;
    if (current.dealer) return phone.contacts.find((entry) => entry.id === current.dealer);
    return savedByNumber(current.number);
});
const callFrom = ref<App>("contacts");
const callChat = ref<string | null>(null);

watch(call, (next, previous) => {
    if (next && !previous) {
        closeForm();
        if (app.value !== "call") {
            callFrom.value = app.value;
            callChat.value = app.value === "chat" ? active.value : null;
        }
        app.value = "call";
    } else if (!next && previous && app.value === "call") {
        if (callFrom.value === "chat" && callChat.value) openChat(callChat.value);
        else openApp(callFrom.value === "call" ? "contacts" : callFrom.value);
    }
});

const tick = ref(Date.now());
const tickTimer = setInterval(() => { tick.value = Date.now(); }, 1000);
const callClock = computed(() => {
    const seconds = call.value?.startedAt ? Math.max(0, Math.floor((tick.value - call.value.startedAt) / 1000)) : 0;
    return `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`;
});

function startCall(target: { dealer?: string; number?: string }) {
    if (call.value && call.value.state !== "ended") return;
    calls.dial(target);
}

function ringContact(entry: Contact) {
    if (entry.kind === "dealer") startCall({ dealer: entry.id });
    else startCall({ number: entry.number });
}

function hangUp() {
    if (call.value?.role === "in" && call.value.state === "ringing") calls.decline();
    else calls.hangUp();
}

function recentName(entry: RecentCall) {
    return entry.name || savedByNumber(entry.number)?.name || entry.number;
}

function recentText(entry: RecentCall) {
    const length = entry.duration ? ` · ${Math.floor(entry.duration / 60)}:${String(entry.duration % 60).padStart(2, "0")}` : "";
    if (entry.outcome === "unknown") return "Not available";
    if (entry.outcome === "missed") return `Missed · ${entry.number}`;
    if (entry.outcome === "declined") return `Declined · ${entry.number}`;
    if (entry.outcome === "busy") return `Busy · ${entry.number}`;
    return `${entry.number}${length}`;
}

onBeforeUnmount(() => clearInterval(tickTimer));

if (calls.current) {
    callFrom.value = "home";
    app.value = "call";
}

const banner = ref<{ dealer: string; name: string; text: string; at: number } | null>(null);
let bannerTimer: ReturnType<typeof setTimeout> | null = null;

watch(() => phone.incoming, (next) => {
    if (!next || gate.value || (app.value === "chat" && active.value === next.dealer)) return;
    banner.value = { ...next };
    if (bannerTimer) clearTimeout(bannerTimer);
    bannerTimer = setTimeout(() => { banner.value = null; }, 4500);
});

function openBanner() {
    const dealer = banner.value?.dealer;
    banner.value = null;
    if (dealer) openChat(dealer);
}

const hoverStars = ref(0);
async function rate(stars: number) {
    if (!active.value) return;
    await phone.rate(active.value, stars);
    hoverStars.value = 0;
}

watch(() => (active.value ? phone.typingDealers[active.value] : false), scrollDown);

watch(thread, () => {
    scrollDown();
    if (active.value && app.value === "chat") phone.markRead(active.value);
}, { deep: true });

function openApp(next: App) {
    if (next !== "chat") active.value = null;
    pending.value = null;
    draft.value = "";
    editContacts.value = false;
    confirmDelete.value = null;
    contactsError.value = "";
    closeForm();
    app.value = next;
}

function goHome() {
    if (gate.value) return;
    openApp("home");
}

function menuKey() {
    if (!gate.value) openApp("messages");
}

async function openChat(dealer: string) {
    closeForm();
    from.value = app.value === "contacts" ? "contacts" : "messages";
    active.value = dealer;
    pending.value = null;
    draft.value = "";
    app.value = "chat";
    await phone.loadThread(dealer);
    scrollDown();
}

function back() {
    if (app.value === "call") return hangUp();
    if (gate.value === "setup") return void (setupEl.value?.back() || phone.close());
    if (gate.value === "lock") return void (lockEl.value?.back() || phone.close());
    if (form.value) return closeForm();
    if (app.value === "chat") return openApp(from.value);
    if (app.value === "compose") return openApp("messages");
    if (app.value === "hschat" && hsChat.value?.back()) return;
    if (app.value === "settings" && settingsEl.value?.back()) return;
    if (app.value === "home") return phone.close();
    openApp("home");
}

function chooseReply(reply: Reply) {
    if (!active.value) return;

    const blank = reply.text.indexOf("___");
    pending.value = reply;
    draft.value = blank >= 0 ? reply.text.slice(0, blank) + reply.text.slice(blank + 3) : reply.text;

    nextTick(() => {
        const input = inputEl.value;
        if (!input) return;
        input.focus();
        const at = blank >= 0 ? blank : draft.value.length;
        input.setSelectionRange(at, at);
    });
}

function matchReply(text: string): { reply: Reply; value?: number } | null {
    const reply = pending.value;
    if (!reply) return null;

    if (!reply.slot) return text === reply.text ? { reply } : null;

    const escaped = reply.text.replace(/[.*+?^${}()|[\]\\]/g, "\\$&").replace("___", "\\s*(\\d+)\\s*");
    const match = new RegExp(`^${escaped}$`, "i").exec(text);
    const value = match ? Number(match[1]) : NaN;
    return Number.isInteger(value) && value > 0 ? { reply, value } : null;
}

function send() {
    if (!active.value || !canSend.value) return;

    const text = draft.value.trim();
    const matched = matchReply(text);

    if (matched && !smsChat.value) {
        const { reply, value } = matched;
        phone.send(active.value, { reply: reply.id, item: reply.item, ...(reply.slot ? { [reply.slot]: value } : {}) }, text);
    } else {
        phone.send(active.value, { text }, text);
    }

    pending.value = null;
    draft.value = "";
}

watch(() => phone.open, (open) => {
    if (open) goHome();
});

watch(gate, (next) => {
    if (next) {
        banner.value = null;
        if (app.value !== "call") openApp("home");
    } else {
        chat.load();
    }
}, { immediate: true });
</script>

<style scoped>
.phone-root {
    width: 266px;
    height: 528px;
    --rim-a: #8b9cff;
    --rim-b: #e05aa8;
}

.phone-root button {
    cursor: pointer;
}

.phone-root :deep(*),
.phone-root :deep(*:focus),
.phone-root :deep(*:focus-visible) {
    outline: none;
    -webkit-tap-highlight-color: transparent;
}

.shell {
    position: absolute;
    inset: 0;
    border-radius: 40px;
    background: linear-gradient(150deg, #2b2e3a 0%, #17181f 42%, #0c0d11 100%);
    box-shadow:
        0 0 0 1.5px #3a3e4b,
        0 0 0 3px #08090c,
        inset 0 1px 0 rgba(255, 255, 255, 0.14),
        inset 0 -1px 0 rgba(0, 0, 0, 0.6),
        0 26px 50px -12px rgba(0, 0, 0, 0.75),
        0 8px 18px rgba(0, 0, 0, 0.45);
}

.shell::before {
    content: "";
    position: absolute;
    inset: 0;
    padding: 1.5px;
    border-radius: inherit;
    background: linear-gradient(160deg, var(--rim-a), transparent 28%, transparent 72%, var(--rim-b));
    -webkit-mask: linear-gradient(#000 0 0) content-box, linear-gradient(#000 0 0);
    -webkit-mask-composite: xor;
    mask: linear-gradient(#000 0 0) content-box exclude, linear-gradient(#000 0 0);
    opacity: 0.6;
    pointer-events: none;
}

.glass {
    position: absolute;
    inset: 7px;
    border-radius: 33px;
    background: linear-gradient(118deg, rgba(255, 255, 255, 0.06) 0%, transparent 32%), #050507;
    box-shadow: inset 0 0 0 1px rgba(255, 255, 255, 0.04);
}

.cam {
    position: absolute;
    left: 30px;
    top: 15px;
    width: 12px;
    height: 12px;
    border-radius: 50%;
    background: radial-gradient(circle at 36% 34%, #6d7fc4 0 1.2px, #1a1f36 2.6px, #07080d 4.5px);
    box-shadow: 0 0 0 1.5px #1b1d25, 0 0 0 2.5px #0b0c10;
}

.sensor {
    position: absolute;
    left: 49px;
    top: 19px;
    width: 4px;
    height: 4px;
    border-radius: 50%;
    background: #15161c;
}

.earpiece {
    position: absolute;
    left: 50%;
    top: 18px;
    width: 52px;
    height: 6px;
    transform: translateX(-50%);
    border-radius: 3px;
    background: radial-gradient(circle, #343846 0.8px, transparent 1.1px) 1px 1px / 3px 3px, #0d0e12;
    box-shadow: inset 0 1px 2px rgba(0, 0, 0, 0.8), 0 0 0 1px #15161c;
}

.led {
    position: absolute;
    right: 30px;
    top: 18px;
    width: 6px;
    height: 6px;
    border-radius: 50%;
    background: #17181f;
    box-shadow: inset 0 0 0 1px #22242d;
}

.led.on {
    background: var(--rim-b);
    box-shadow: 0 0 6px 1px var(--rim-b);
    animation: led-pulse 2.4s ease-in-out infinite;
}

@keyframes led-pulse {
    0%, 100% { opacity: 1; }
    50% { opacity: 0.25; }
}

.side {
    position: absolute;
    width: 3px;
    background: linear-gradient(90deg, #0d0e12, #3a3e4b);
}

.side-vol {
    left: -3px;
    top: 104px;
    height: 64px;
    border-radius: 2px 0 0 2px;
    background: linear-gradient(270deg, #0d0e12, #3a3e4b) top / 100% 31px no-repeat,
        linear-gradient(270deg, #0d0e12, #3a3e4b) bottom / 100% 31px no-repeat;
}

.side-action {
    left: -3px;
    top: 186px;
    height: 26px;
    border-radius: 2px 0 0 2px;
    background: linear-gradient(270deg, #5a2347, var(--rim-b));
}

.side-power {
    right: -3px;
    top: 132px;
    height: 44px;
    border-radius: 0 2px 2px 0;
}

.screen {
    position: absolute;
    left: 14px;
    top: 50px;
    width: 238px;
    height: 416px;
    border-radius: 6px;
    display: flex;
    flex-direction: column;
    overflow: hidden;
    color: #fff;
    background: radial-gradient(120% 80% at 20% 0%, #4b5fd6 0%, transparent 60%),
        radial-gradient(120% 90% at 100% 100%, #b03a8c 0%, transparent 55%),
        #141629;
}

.status {
    height: 18px;
    flex: none;
    display: flex;
    align-items: center;
    padding: 0 6px;
    font-size: 10px;
    background: rgba(0, 0, 0, 0.25);
}

.home {
    flex: 1;
    display: flex;
    flex-direction: column;
}

.app-icon {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 3px;
}

.icon {
    position: relative;
    width: 38px;
    height: 38px;
    border-radius: 12px;
    display: flex;
    align-items: center;
    justify-content: center;
    box-shadow: 0 2px 6px rgba(0, 0, 0, 0.35);
}

.icon.hschat {
    background: linear-gradient(135deg, #7c4dff, #b03a8c);
}

.label {
    font-size: 9px;
    text-shadow: 0 1px 2px rgba(0, 0, 0, 0.6);
}

.badge {
    position: absolute;
    top: -4px;
    right: -4px;
    min-width: 15px;
    height: 15px;
    padding: 0 3px;
    border-radius: 999px;
    background: #ea4335;
    font-size: 9px;
    font-weight: 700;
    line-height: 15px;
}

.app {
    flex: 1;
    min-height: 0;
    display: flex;
    flex-direction: column;
    background: #121212;
}

.app-bar {
    height: 36px;
    flex: none;
    display: flex;
    align-items: center;
    gap: 6px;
    padding: 0 6px;
    background: #1e1e1e;
}

.app-bar h2 {
    font-size: 13px;
    font-weight: 600;
}

.bar-btn {
    width: 26px;
    height: 26px;
    flex: none;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 999px;
}

.bar-btn:hover {
    background: rgba(255, 255, 255, 0.1);
}

.scroll {
    flex: 1;
    min-height: 0;
    overflow-y: auto;
    scrollbar-width: none;
}

.scroll::-webkit-scrollbar,
.chips::-webkit-scrollbar {
    display: none;
}

.empty {
    padding: 16px;
    text-align: center;
    font-size: 11px;
    opacity: 0.6;
}

.sim-banner {
    display: flex;
    align-items: center;
    gap: 6px;
    margin: 6px 8px;
    padding: 6px 8px;
    border-radius: 10px;
    background: rgba(242, 139, 130, 0.12);
    color: #f28b82;
    font-size: 10px;
    line-height: 1.3;
}

.list-row {
    width: 100%;
    display: flex;
    align-items: center;
    gap: 8px;
    padding: 7px 8px;
}

.list-row:hover {
    background: rgba(255, 255, 255, 0.06);
}

.avatar {
    width: 30px;
    height: 30px;
    flex: none;
    border-radius: 999px;
    display: flex;
    align-items: center;
    justify-content: center;
    font-size: 13px;
    font-weight: 700;
}

.avatar.tiny {
    width: 16px;
    height: 16px;
    font-size: 9px;
}

.avatar.small {
    width: 24px;
    height: 24px;
    font-size: 11px;
}

.count {
    min-width: 17px;
    height: 17px;
    padding: 0 4px;
    border-radius: 999px;
    background: #8ab4f8;
    color: #0b1d3a;
    font-size: 10px;
    font-weight: 700;
    line-height: 17px;
}

.chat {
    display: flex;
    flex-direction: column;
    gap: 4px;
    padding: 8px;
}

.bubble {
    max-width: 80%;
    padding: 5px 9px;
    font-size: 11px;
    line-height: 1.3;
    word-break: break-word;
    border-radius: 14px;
}

.bubble.them {
    align-self: flex-start;
    background: #2d2f33;
    border-bottom-left-radius: 4px;
}

.heads-up {
    position: absolute;
    top: 22px;
    left: 6px;
    right: 6px;
    z-index: 60;
    display: flex;
    align-items: center;
    gap: 7px;
    padding: 7px 9px;
    border-radius: 14px;
    background: rgba(40, 42, 48, 0.97);
    box-shadow: 0 6px 18px rgba(0, 0, 0, 0.5);
}

.heads-up-enter-active,
.heads-up-leave-active {
    transition: transform 0.3s cubic-bezier(0.2, 0.9, 0.3, 1.2), opacity 0.3s;
}

.heads-up-enter-from,
.heads-up-leave-to {
    transform: translateY(-130%);
    opacity: 0;
}

.call-screen {
    background: linear-gradient(180deg, #1b2a3a 0%, #0d1117 100%);
}

.avatar.huge {
    width: 76px;
    height: 76px;
    font-size: 32px;
}

.avatar.ringing {
    animation: ring-pulse 1.6s infinite;
}

@keyframes ring-pulse {
    0% {
        box-shadow: 0 0 0 0 rgba(129, 201, 149, 0.45);
    }
    100% {
        box-shadow: 0 0 0 22px rgba(129, 201, 149, 0);
    }
}

.answer {
    width: 52px;
    height: 52px;
    border-radius: 999px;
    display: flex;
    align-items: center;
    justify-content: center;
    background: #1e8e3e;
    box-shadow: 0 4px 12px rgba(30, 142, 62, 0.45);
    animation: answer-wiggle 1.2s infinite;
}

@keyframes answer-wiggle {
    0%, 70%, 100% { transform: rotate(0); }
    75% { transform: rotate(-12deg); }
    85% { transform: rotate(12deg); }
}

.call-options {
    display: flex;
    justify-content: center;
    gap: 26px;
    margin-bottom: 26px;
}

.call-option:disabled {
    opacity: 0.35;
    cursor: default;
}

.call-status {
    height: 18px;
    margin-top: 4px;
    display: flex;
    align-items: center;
    justify-content: center;
    gap: 6px;
    font-size: 11px;
}

.hold-badge {
    display: inline-flex;
    align-items: center;
    gap: 3px;
    padding: 1px 7px;
    border-radius: 999px;
    background: rgba(253, 214, 99, 0.15);
    color: #fdd663;
    font-size: 9px;
    line-height: 14px;
}

.call-option {
    width: 46px;
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 3px;
    font-size: 9px;
    opacity: 0.85;
}

.call-option-icon {
    width: 40px;
    height: 40px;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 999px;
    background: rgba(255, 255, 255, 0.1);
    transition: background 0.15s, color 0.15s;
}

.call-option.on .call-option-icon {
    background: #fff;
    color: #1b2a3a;
}

.hang-up:disabled {
    opacity: 0.5;
}

.hang-up {
    width: 52px;
    height: 52px;
    border-radius: 999px;
    display: flex;
    align-items: center;
    justify-content: center;
    background: #d93025;
    box-shadow: 0 4px 12px rgba(217, 48, 37, 0.45);
}

.dial-display {
    padding: 14px 0 6px;
    text-align: center;
}

.dial-key {
    height: 42px;
    width: 42px;
    margin: 0 auto;
    display: flex;
    flex-direction: column;
    align-items: center;
    justify-content: center;
    gap: 1px;
    border-radius: 999px;
    background: rgba(255, 255, 255, 0.06);
}

.dial-key:active {
    background: rgba(255, 255, 255, 0.16);
}

.dial-call {
    width: 44px;
    height: 44px;
    border-radius: 999px;
    display: flex;
    align-items: center;
    justify-content: center;
    background: #1e8e3e;
}

.dial-call:disabled {
    opacity: 0.4;
    cursor: default;
}

.phone-tabs {
    flex: none;
    display: grid;
    grid-template-columns: repeat(3, 1fr);
    background: #1e1e1e;
}

.phone-tab {
    display: flex;
    flex-direction: column;
    align-items: center;
    gap: 1px;
    padding: 5px 0 6px;
    font-size: 9px;
    opacity: 0.55;
}

.phone-tab.on {
    opacity: 1;
    color: #81c995;
}

.stars {
    display: inline-flex;
    flex: none;
    align-items: center;
    gap: 1px;
    color: #fdd663;
    font-size: 9px;
    font-weight: 600;
}

.rate {
    flex: none;
    display: flex;
    align-items: center;
    justify-content: space-between;
    gap: 6px;
    margin: 0 6px 4px;
    padding: 5px 8px;
    border-radius: 10px;
    background: rgba(253, 214, 99, 0.1);
}

.bubble.typing {
    display: flex;
    align-items: center;
    gap: 3px;
    padding: 8px 10px;
}

.bubble.typing span {
    width: 5px;
    height: 5px;
    border-radius: 999px;
    background: rgba(255, 255, 255, 0.7);
    animation: typing-dot 1.2s infinite ease-in-out;
}

.bubble.typing span:nth-child(2) {
    animation-delay: 0.15s;
}

.bubble.typing span:nth-child(3) {
    animation-delay: 0.3s;
}

@keyframes typing-dot {
    0%, 60%, 100% {
        opacity: 0.35;
        transform: translateY(0);
    }
    30% {
        opacity: 1;
        transform: translateY(-3px);
    }
}

.bubble.me {
    align-self: flex-end;
    background: #1a73e8;
    border-bottom-right-radius: 4px;
}

.chips {
    flex: none;
    display: flex;
    gap: 5px;
    padding: 4px 6px;
    overflow-x: auto;
    scrollbar-width: none;
}

.chip {
    flex: none;
    padding: 4px 9px;
    border: 1px solid rgba(138, 180, 248, 0.6);
    border-radius: 999px;
    color: #8ab4f8;
    font-size: 10px;
    white-space: nowrap;
}

.chip:hover {
    background: rgba(138, 180, 248, 0.12);
}

.composer {
    flex: none;
    display: flex;
    align-items: center;
    gap: 5px;
    padding: 5px 6px 7px;
}

.field {
    height: 28px;
    min-width: 0;
    padding: 0 10px;
    border-radius: 999px;
    background: #2d2f33;
    color: #fff;
    font-size: 11px;
    outline: none;
    user-select: text;
}

.field::placeholder {
    color: rgba(255, 255, 255, 0.45);
}

.send {
    width: 28px;
    height: 28px;
    flex: none;
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 999px;
    background: #1a73e8;
}

.send:disabled {
    background: #3c4043;
    cursor: default;
}

.keys {
    position: absolute;
    left: 14px;
    right: 14px;
    top: 474px;
    height: 36px;
    display: flex;
    align-items: center;
    justify-content: space-between;
    padding: 0 22px;
}

.hw {
    display: flex;
    align-items: center;
    justify-content: center;
    border-radius: 10px;
    color: #6b7084;
    transition: color 0.15s, background 0.15s, transform 0.1s;
}

.hw-side {
    width: 34px;
    height: 26px;
}

.hw-side:hover {
    color: #c3c8d8;
}

.hw-home {
    width: 64px;
    height: 22px;
    border-radius: 11px;
    background: linear-gradient(180deg, #1c1e26, #101116);
    box-shadow: inset 0 0 0 1px #2c2f3a, inset 0 1px 0 rgba(255, 255, 255, 0.06), 0 1px 2px rgba(0, 0, 0, 0.6);
}

.home-bar {
    width: 22px;
    height: 3px;
    border-radius: 2px;
    background: #3a3e4b;
    transition: background 0.2s, box-shadow 0.2s;
}

.home-bar.on {
    background: linear-gradient(90deg, var(--rim-a), var(--rim-b));
    box-shadow: 0 0 6px rgba(224, 90, 168, 0.7);
}

.hw:active {
    transform: scale(0.94);
    background-color: rgba(255, 255, 255, 0.05);
}
.sheet {
    position: absolute;
    left: 0;
    right: 0;
    top: 18px;
    bottom: 0;
    z-index: 50;
    display: flex;
    flex-direction: column;
    background: #121212;
}

.text-btn {
    flex: none;
    padding: 4px 10px;
    border-radius: 999px;
    color: #8ab4f8;
    font-size: 11px;
    font-weight: 600;
    white-space: nowrap;
}

.text-btn:hover {
    background: rgba(138, 180, 248, 0.12);
}

.text-btn:disabled {
    opacity: 0.4;
    cursor: default;
}

.form-label {
    padding-left: 10px;
    font-size: 9px;
    letter-spacing: 0.06em;
    text-transform: uppercase;
    opacity: 0.55;
}

.form-error {
    min-height: 14px;
    overflow: hidden;
    color: #f28b82;
    font-size: 10px;
    line-height: 14px;
    text-overflow: ellipsis;
    white-space: nowrap;
}

.section-label {
    flex: none;
    padding: 6px 10px 2px;
    font-size: 9px;
    letter-spacing: 0.06em;
    text-transform: uppercase;
    opacity: 0.5;
}

.danger-pill {
    flex: none;
    height: 22px;
    padding: 0 9px;
    border-radius: 999px;
    background: #d93025;
    font-size: 10px;
    font-weight: 600;
    white-space: nowrap;
}
</style>
