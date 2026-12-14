#!/bin/bash
# Установка Home Assistant Supervised на Debian (OrangePi)
# Скрипт с сохранением прогресса между перезагрузками

PROGRESS_FILE="/var/tmp/haos_install_progress"

# Список шагов
steps=(
  "Обновление Debian"
  "Установка необходимых утилит"
  "Включение AppArmor и CGroupV1 (требуется перезагрузка)"
  "Проверка AppArmor нажмите q"
  "Проверка CGroupV1"
  "Установка Docker"
  "Добавление пользователя в группу docker"
  "Установка OS-Agent"
  "Установка Home Assistant Supervised"
  "Финальные исправления и перезагрузка"
)

# Функции шагов
step1() {
    sudo apt update -y && sudo apt upgrade -y
    sudo reboot
}
step2() {
    sudo apt install -y apparmor cifs-utils curl dbus jq libglib2.0-bin lsb-release \
        network-manager nfs-common systemd-journal-remote systemd-resolved udisks2 wget
}
step3() {
    echo "extraargs=apparmor=1 security=apparmor" | sudo tee -a /boot/armbianEnv.txt
    sudo sed -i -e "1 s/\$/ systemd.unified_cgroup_hierarchy=0/" /boot/armbianEnv.txt
    sudo update-initramfs -u
    sudo reboot
}
step4() {
    sudo systemctl status apparmor.service
}
step5() {
    findmnt -lo source,target,fstype,options -t cgroup,cgroup2
}
step6() {
    curl -fsSL get.docker.com | sh
}
step7() {
    read -p "Введите имя пользователя для добавления в группу docker: " username
    sudo usermod -aG docker "$username"
    sudo usermod -aG docker root
}
step8() {
    wget https://github.com/home-assistant/os-agent/releases/download/1.14.0/os-agent_1.14.0_linux_aarch64.deb #https://github.com/home-assistant/os-agent/releases/download/1.6.0/os-agent_1.6.0_linux_aarch64.deb
    sudo dpkg -i os-agent_1.14.0_linux_aarch64.deb
    gdbus introspect --system --dest io.hass.os --object-path /io/hass/os
}
step9() {
    wget https://github.com/ShohninDmitriy/supervised-installer/releases/download/4.0.1/homeassistant-supervised13.deb #https://github.com/home-assistant/supervised-installer/releases/latest/download/homeassistant-supervised.deb
    sudo apt install -y ./homeassistant-supervised13.deb || sudo apt --fix-broken install -y
}
step10() {
    sudo systemctl enable systemd-resolved.service
    sudo systemd-resolve --flush-caches
    sudo /etc/init.d/networking restart
    sudo reboot
}

run_step() {
    local step_num=$1
    local func="step${step_num}"
    echo "=== Выполняется шаг $step_num: ${steps[$((step_num-1))]} ==="
    $func
    echo $((step_num+1)) > "$PROGRESS_FILE"
}

# Меню запуска
if [[ -f $PROGRESS_FILE ]]; then
    saved_step=$(cat "$PROGRESS_FILE")
    echo "Обнаружен сохранённый прогресс: следующий шаг №$saved_step — ${steps[$((saved_step-1))]}"
else
    saved_step=1
fi

echo "Хотите:"
echo "1) Продолжить с шага $saved_step"
echo "2) Выбрать шаг вручную"
read -p "Ваш выбор (1/2): " choice

if [[ "$choice" == "2" ]]; then
    echo "Доступные шаги:"
    for i in "${!steps[@]}"; do
        echo "$((i+1))) ${steps[$i]}"
    done
    read -p "Введите номер шага: " saved_step
    echo "$saved_step" > "$PROGRESS_FILE"
fi

# Запуск всех шагов подряд до перезагрузки или конца
total=${#steps[@]}
while [[ $saved_step -le $total ]]; do
    run_step $saved_step
    ((saved_step++))
done

echo "✅ Установка завершена!"
rm -f "$PROGRESS_FILE"

