CREATE TABLE IF NOT EXISTS `hype_addictions` (
  `identifier` VARCHAR(64) NOT NULL,
  `substance` VARCHAR(32) NOT NULL,
  `puffs` INT NOT NULL DEFAULT 0,
  `addicted` TINYINT(1) NOT NULL DEFAULT 0,
  `level` FLOAT NOT NULL DEFAULT 0,
  `excess` FLOAT NOT NULL DEFAULT 0,
  `treatment` LONGTEXT NULL,
  `name` VARCHAR(128) NULL,
  `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`identifier`, `substance`)
);

CREATE TABLE IF NOT EXISTS `hype_addictions_settings` (
  `key` VARCHAR(32) NOT NULL PRIMARY KEY,
  `value` LONGTEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS `hype_addictions_sims` (
  `number` VARCHAR(16) NOT NULL PRIMARY KEY,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS `hype_addictions_phones` (
  `serial` VARCHAR(16) NOT NULL PRIMARY KEY,
  `profile_name` VARCHAR(32) NULL,
  `profile_color` VARCHAR(7) NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS `hype_addictions_phone_messages` (
  `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  `serial` VARCHAR(16) NOT NULL,
  `dealer` VARCHAR(32) NOT NULL,
  `sender` VARCHAR(4) NOT NULL,
  `text` VARCHAR(255) NOT NULL,
  `is_read` TINYINT(1) NOT NULL DEFAULT 1,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY `serial_dealer` (`serial`, `dealer`)
);

-- HSChat (phone app): referral codes, accounts (one per phone serial), rooms, messages, listings
CREATE TABLE IF NOT EXISTS `hype_addictions_chat_codes` (
  `code` VARCHAR(16) NOT NULL PRIMARY KEY,
  `identifier` VARCHAR(64) NOT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `used_at` TIMESTAMP NULL DEFAULT NULL,
  `used_serial` VARCHAR(16) NULL,
  KEY `identifier` (`identifier`)
) DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `hype_addictions_chat_accounts` (
  `serial` VARCHAR(16) NOT NULL PRIMARY KEY,
  `username` VARCHAR(24) NOT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY `username` (`username`)
) DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `hype_addictions_chat_rooms` (
  `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  `name` VARCHAR(24) NOT NULL,
  `owner_serial` VARCHAR(16) NULL,
  `password` VARCHAR(32) NULL,
  `fixed_id` VARCHAR(24) NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY `name` (`name`),
  UNIQUE KEY `fixed_id` (`fixed_id`)
) DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `hype_addictions_chat_members` (
  `room_id` INT NOT NULL,
  `serial` VARCHAR(16) NOT NULL,
  PRIMARY KEY (`room_id`, `serial`),
  KEY `serial` (`serial`)
) DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `hype_addictions_chat_messages` (
  `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  `channel` VARCHAR(48) NOT NULL,
  `sender_serial` VARCHAR(16) NOT NULL,
  `kind` VARCHAR(8) NOT NULL DEFAULT 'text',
  `text` VARCHAR(255) NOT NULL,
  `x` FLOAT NULL,
  `y` FLOAT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY `channel_id` (`channel`, `id`)
) DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `hype_addictions_chat_reads` (
  `serial` VARCHAR(16) NOT NULL,
  `channel` VARCHAR(48) NOT NULL,
  `last_id` INT NOT NULL DEFAULT 0,
  `delivered_id` INT NOT NULL DEFAULT 0,
  PRIMARY KEY (`serial`, `channel`)
) DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS `hype_addictions_chat_listings` (
  `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  `seller_serial` VARCHAR(16) NOT NULL,
  `title` VARCHAR(40) NOT NULL,
  `price` INT NOT NULL,
  `description` VARCHAR(200) NOT NULL DEFAULT '',
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  `expires_at` DATETIME NOT NULL,
  KEY `expires_at` (`expires_at`)
) DEFAULT CHARSET=utf8mb4;

-- Phone VPN subscriptions (per phone serial)
CREATE TABLE IF NOT EXISTS `hype_addictions_vpn` (
  `serial` VARCHAR(16) NOT NULL PRIMARY KEY,
  `expires_at` DATETIME NOT NULL
);

-- Dealer ratings: one vote (1-5 stars) per character and dealer, after a deal
CREATE TABLE IF NOT EXISTS `hype_addictions_dealer_ratings` (
  `identifier` VARCHAR(64) NOT NULL,
  `dealer` VARCHAR(32) NOT NULL,
  `stars` TINYINT NOT NULL,
  `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`identifier`, `dealer`)
);

-- Phone call log (Recents), per phone serial
CREATE TABLE IF NOT EXISTS `hype_addictions_phone_calls` (
  `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  `serial` VARCHAR(16) NOT NULL,
  `number` VARCHAR(16) NOT NULL,
  `dealer` VARCHAR(32) NULL,
  `outcome` VARCHAR(12) NOT NULL,
  `duration` INT NULL,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY `serial` (`serial`)
);

-- Phone book, per phone serial. number = digits only (5550142)
CREATE TABLE IF NOT EXISTS `hype_addictions_phone_contacts` (
  `serial` VARCHAR(16) NOT NULL,
  `number` VARCHAR(16) NOT NULL,
  `name` VARCHAR(32) NOT NULL,
  PRIMARY KEY (`serial`, `number`)
) DEFAULT CHARSET=utf8mb4;

-- First-use setup and screen lock, per phone serial. pin = hash of the 4-digit PIN (NULL = no screen lock).
-- Phones from before the setup screen have no row and count as set up
CREATE TABLE IF NOT EXISTS `hype_addictions_phone_setup` (
  `serial` VARCHAR(16) NOT NULL PRIMARY KEY,
  `done` TINYINT(1) NOT NULL DEFAULT 0,
  `pin` VARCHAR(16) NULL,
  `wallpaper` VARCHAR(16) NOT NULL DEFAULT 'aurora',
  `failed` INT NOT NULL DEFAULT 0,
  `locked_until` INT NOT NULL DEFAULT 0
);

-- Phones whose book already got the starting contacts (Dealers -> unlocks.startContacts)
CREATE TABLE IF NOT EXISTS `hype_addictions_phone_seeded` (
  `serial` VARCHAR(16) NOT NULL PRIMARY KEY
);

-- Text messages between players, per SIM number (digits only). They follow the SIM card, like real SMS
CREATE TABLE IF NOT EXISTS `hype_addictions_sms` (
  `id` INT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  `sender` VARCHAR(16) NOT NULL,
  `receiver` VARCHAR(16) NOT NULL,
  `text` VARCHAR(255) NOT NULL,
  `delivered` TINYINT(1) NOT NULL DEFAULT 0,
  `is_read` TINYINT(1) NOT NULL DEFAULT 0,
  `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  KEY `sender` (`sender`),
  KEY `receiver` (`receiver`)
) DEFAULT CHARSET=utf8mb4;

-- Per character counters that unlock dealer numbers: deals done, money spent at the pharmacy, hints already given
CREATE TABLE IF NOT EXISTS `hype_addictions_progress` (
  `identifier` VARCHAR(64) NOT NULL,
  `name` VARCHAR(32) NOT NULL,
  `value` INT NOT NULL DEFAULT 0,
  PRIMARY KEY (`identifier`, `name`)
);
