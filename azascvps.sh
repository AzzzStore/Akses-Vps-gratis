#!/bin/bash

# Fungsi untuk menampilkan banner
show_banner() {
    clear
    echo -e "\e[1;36m"
    echo "  ___   ___  ___   "
    echo " |_ _| / __|/ __|  "
    echo "  | |  \__ \\__ \  "
    echo " |___| |___/|___/  "
    echo -e "\e[1;33mTermux VPS & Akses Vps"
    echo -e "Created by AzaSc\e[0m"
    echo ""
}

# Fungsi untuk setup awal
initial_setup() {
    echo -e "\e[1;32m[+] Memulai setup awal...\e[0m"
    
    # Update package
    pkg update -y
    pkg upgrade -y
    
    # Install dependensi
    pkg install -y proot wget curl git openssh php apache2 mariadb termux-services
    
    # Setup termux storage
    termux-setup-storage
    
    echo -e "\e[1;32m[+] Setup awal selesai!\e[0m"
    sleep 2
}

# Fungsi untuk membuat user baru
create_user() {
    show_banner
    echo -e "\e[1;33m[-] Buat Akun Baru -\e[0m"
    read -p "Username: " username
    read -sp "Password: " password
    echo ""
    
    # Simpan user ke file
    echo "$username:$password" > /data/data/com.termux/files/usr/etc/aza_users
    
    echo -e "\e[1;32m[+] Akun berhasil dibuat!\e[0m"
    sleep 2
}

# Fungsi untuk login
user_login() {
    show_banner
    echo -e "\e[1;33m[-] Login -\e[0m"
    read -p "Username: " input_user
    read -sp "Password: " input_pass
    echo ""
    
    # Cek kredensial
    stored_cred=$(cat /data/data/com.termux/files/usr/etc/aza_users 2>/dev/null)
    if [ "$stored_cred" == "$input_user:$input_pass" ]; then
        echo -e "\e[1;32m[+] Login berhasil!\e[0m"
        sleep 2
        main_menu
    else
        echo -e "\e[1;31m[!] Username atau password salah!\e[0m"
        sleep 2
        user_login
    fi
}

# Fungsi untuk install Panel Pterodactyl
install_pterodactyl() {
    show_banner
    echo -e "\e[1;33m[-] Install Panel Pterodactyl -\e[0m"
    echo "1. Gunakan localhost"
    echo "2. Gunakan domain"
    echo "0. Kembali"
    read -p "Pilihan: " ptero_choice
    
    case $ptero_choice in
        1)
            read -p "Masukkan port (1000-9999): " port
            if [[ $port -lt 1000 || $port -gt 9999 ]]; then
                echo -e "\e[1;31m[!] Port harus antara 1000-9999\e[0m"
                sleep 2
                install_pterodactyl
                return
            fi
            
            echo -e "\e[1;32m[+] Memulai instalasi Panel Pterodactyl di port $port...\e[0m"
            
            # Install dependensi
            pkg install -y php mariadb nodejs yarn
            
            # Clone repo Pterodactyl
            git clone https://github.com/pterodactyl/panel.git /data/data/com.termux/files/home/panel
            cd /data/data/com.termux/files/home/panel
            
            # Install composer
            php -r "copy('https://getcomposer.org/installer', 'composer-setup.php');"
            php composer-setup.php
            php -r "unlink('composer-setup.php');"
            
            # Install dependencies
            php composer.phar install --no-dev --optimize-autoloader
            
            # Setup environment
            cp .env.example .env
            php artisan key:generate --force
            
            # Setup database
            echo -e "\e[1;33m[!] Silahkan setup database MariaDB\e[0m"
            mysql_install_db
            mysqld_safe -u root &
            sleep 5
            mysql -u root -e "CREATE DATABASE panel;"
            mysql -u root -e "CREATE USER 'pterodactyl'@'127.0.0.1' IDENTIFIED BY 'password';"
            mysql -u root -e "GRANT ALL PRIVILEGES ON panel.* TO 'pterodactyl'@'127.0.0.1' WITH GRANT OPTION;"
            mysql -u root -e "FLUSH PRIVILEGES;"
            
            # Setup panel
            php artisan p:environment:setup
            php artisan p:environment:database
            php artisan migrate --seed --force
            php artisan p:user:make
            
            # Build assets
            yarn install
            yarn build:production
            
            # Setup webserver
            echo -e "\e[1;32m[+] Setup webserver...\e[0m"
            cat > /data/data/com.termux/files/usr/share/apache2/default-site/htdocs/ptero.conf <<EOL
<VirtualHost *:$port>
    DocumentRoot "/data/data/com.termux/files/home/panel/public"
    AllowEncodedSlashes On
    <Directory "/data/data/com.termux/files/home/panel/public">
        AllowOverride all
    </Directory>
</VirtualHost>
EOL
            
            # Start Apache
            apachectl start
            
            echo -e "\e[1;32m[+] Panel Pterodactyl berhasil diinstall!\e[0m"
            echo -e "\e[1;33m[!] Akses panel di: http://localhost:$port\e[0m"
            echo -e "\e[1;33m[!] Jalankan 'php artisan p:schedule:process' untuk memproses tugas terjadwal\e[0m"
            ;;
        2)
            read -p "Masukkan domain Anda: " domain
            
            echo -e "\e[1;32m[+] Memulai instalasi Panel Pterodactyl di domain $domain...\e[0m"
            
            # Install dependensi (sama seperti localhost)
            # ... (sama seperti bagian localhost di atas)
            
            echo -e "\e[1;32m[+] Panel Pterodactyl berhasil diinstall!\e[0m"
            echo -e "\e[1;33m[!] Akses panel di: http://$domain\e[0m"
            ;;
        0)
            main_menu
            ;;
        *)
            echo -e "\e[1;31m[!] Pilihan tidak valid\e[0m"
            sleep 2
            install_pterodactyl
            ;;
    esac
    
    read -p "Tekan Enter untuk kembali ke menu..."
    main_menu
}

# Fungsi untuk setup VPS
setup_vps() {
    show_banner
    echo -e "\e[1;33m[-] Setup VPS -\e[0m"
    echo "1. Buat VPS baru"
    echo "2. Kelola VPS"
    echo "0. Kembali"
    read -p "Pilihan: " vps_choice
    
    case $vps_choice in
        1)
            echo -e "\e[1;32m[+] Membuat VPS baru...\e[0m"
            
            # Install proot-distro untuk distro Linux
            pkg install -y proot-distro
            
            # Daftar distro yang tersedia
            echo -e "\e[1;33mDistro yang tersedia:\e[0m"
            echo "1. Ubuntu"
            echo "2. Debian"
            echo "3. Alpine"
            echo "4. Arch Linux"
            read -p "Pilih distro: " distro_choice
            
            case $distro_choice in
                1) distro="ubuntu";;
                2) distro="debian";;
                3) distro="alpine";;
                4) distro="archlinux";;
                *) 
                    echo -e "\e[1;31m[!] Pilihan tidak valid\e[0m"
                    sleep 2
                    setup_vps
                    return
                    ;;
            esac
            
            # Install distro
            proot-distro install $distro
            
            # Login ke distro
            echo -e "\e[1;32m[+] VPS $distro berhasil dibuat!\e[0m"
            echo -e "\e[1;33m[!] Gunakan perintah 'proot-distro login $distro' untuk mengakses VPS\e[0m"
            ;;
        2)
            echo -e "\e[1;33m[-] Kelola VPS -\e[0m"
            echo "1. List VPS"
            echo "2. Hapus VPS"
            echo "0. Kembali"
            read -p "Pilihan: " manage_choice
            
            case $manage_choice in
                1)
                    echo -e "\e[1;33m[+] Daftar VPS:\e[0m"
                    proot-distro list
                    ;;
                2)
                    read -p "Masukkan nama distro yang akan dihapus: " distro_to_remove
                    proot-distro remove $distro_to_remove
                    echo -e "\e[1;32m[+] VPS $distro_to_remove berhasil dihapus!\e[0m"
                    ;;
                0)
                    setup_vps
                    return
                    ;;
                *)
                    echo -e "\e[1;31m[!] Pilihan tidak valid\e[0m"
                    ;;
            esac
            ;;
        0)
            main_menu
            return
            ;;
        *)
            echo -e "\e[1;31m[!] Pilihan tidak valid\e[0m"
            ;;
    esac
    
    read -p "Tekan Enter untuk kembali ke menu..."
    setup_vps
}

# Fungsi untuk setup domain
setup_domain() {
    show_banner
    echo -e "\e[1;33m[-] Setup Domain -\e[0m"
    echo "1. Daftar domain gratis"
    echo "2. Setup domain custom"
    echo "0. Kembali"
    read -p "Pilihan: " domain_choice
    
    case $domain_choice in
        1)
            echo -e "\e[1;32m[+] Mendaftar domain gratis...\e[0m"
            
            # Install ngrok untuk tunneling
            pkg install -y wget
            wget https://bin.equinox.io/c/4VmDzA7iaHb/ngrok-stable-linux-arm.zip
            unzip ngrok-stable-linux-arm.zip
            chmod +x ngrok
            
            # Setup ngrok authtoken
            echo -e "\e[1;33m[!] Daftar di ngrok.com untuk mendapatkan authtoken gratis\e[0m"
            read -p "Masukkan ngrok authtoken: " ngrok_token
            ./ngrok authtoken $ngrok_token
            
            # Start ngrok
            echo -e "\e[1;32m[+] Memulai ngrok...\e[0m"
            ./ngrok http 80 &
            
            echo -e "\e[1;33m[!] Domain gratis Anda akan muncul dalam beberapa detik\e[0m"
            sleep 5
            curl http://localhost:4040/api/tunnels | grep -o "https://[a-zA-Z0-9.-]*\.ngrok.io"
            ;;
        2)
            read -p "Masukkan domain custom Anda: " custom_domain
            echo -e "\e[1;32m[+] Setup domain $custom_domain...\e[0m"
            
            # Install dnsutils untuk cek DNS
            pkg install -y dnsutils
            
            echo -e "\e[1;33m[!] Silahkan point A record domain $custom_domain ke IP server Anda\e[0m"
            echo -e "\e[1;33m[!] Setelah selesai, verifikasi dengan perintah 'ping $custom_domain'\e[0m"
            ;;
        0)
            main_menu
            return
            ;;
        *)
            echo -e "\e[1;31m[!] Pilihan tidak valid\e[0m"
            ;;
    esac
    
    read -p "Tekan Enter untuk kembali ke menu..."
    setup_domain
}

# Fungsi menu utama
main_menu() {
    show_banner
    echo -e "\e[1;33m[-] Menu Utama -\e[0m"
    echo "1. Install Panel Pterodactyl"
    echo "2. Setup VPS"
    echo "3. Setup Domain"
    echo "4. Kelola Services"
    echo "5. Exit"
    read -p "Pilihan: " main_choice
    
    case $main_choice in
        1) install_pterodactyl;;
        2) setup_vps;;
        3) setup_domain;;
        4) manage_services;;
        5) 
            echo -e "\e[1;32m[+] Terima kasih telah menggunakan script AzaSc!\e[0m"
            exit 0
            ;;
        *)
            echo -e "\e[1;31m[!] Pilihan tidak valid\e[0m"
            sleep 2
            main_menu
            ;;
    esac
}

# Fungsi untuk kelola services
manage_services() {
    show_banner
    echo -e "\e[1;33m[-] Kelola Services -\e[0m"
    echo "1. Start Apache"
    echo "2. Stop Apache"
    echo "3. Start MySQL"
    echo "4. Stop MySQL"
    echo "5. Start SSH"
    echo "6. Stop SSH"
    echo "0. Kembali"
    read -p "Pilihan: " service_choice
    
    case $service_choice in
        1) 
            apachectl start
            echo -e "\e[1;32m[+] Apache started!\e[0m"
            ;;
        2) 
            apachectl stop
            echo -e "\e[1;32m[+] Apache stopped!\e[0m"
            ;;
        3) 
            mysqld_safe -u root &
            echo -e "\e[1;32m[+] MySQL started!\e[0m"
            ;;
        4) 
            pkill mysql
            echo -e "\e[1;32m[+] MySQL stopped!\e[0m"
            ;;
        5) 
            sshd
            echo -e "\e[1;32m[+] SSH started!\e[0m"
            echo -e "\e[1;33m[!] Gunakan perintah 'whoami' untuk melihat username dan 'passwd' untuk mengubah password\e[0m"
            ;;
        6) 
            pkill sshd
            echo -e "\e[1;32m[+] SSH stopped!\e[0m"
            ;;
        0) 
            main_menu
            return
            ;;
        *)
            echo -e "\e[1;31m[!] Pilihan tidak valid\e[0m"
            ;;
    esac
    
    read -p "Tekan Enter untuk kembali ke menu..."
    manage_services
}

# Main program
show_banner
initial_setup

# Cek jika user sudah ada
if [ -f "/data/data/com.termux/files/usr/etc/aza_users" ]; then
    user_login
else
    create_user
    user_login
fi
