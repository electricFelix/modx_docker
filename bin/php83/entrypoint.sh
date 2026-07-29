#!/bin/sh

WEBROOT="/var/www/html"
APACHE_USER="www-data"
APACHE_GROUP="www-data"
GITIFY_REPO="https://github.com/electricFelix/modx_gitify_basic_project.git"
GITIFY_TMP="/tmp/modx_gitify_basic_project"
PRIVATE_REPO="github.com/electricFelix/modx_site_via_codex.git"
PRIVATE_TMP="/tmp/modx_site_via_codex"

# Проверяем, пуста ли директория
if [ -z "$(ls -A ${WEBROOT})" ]; then
    echo "Установка MODX..."
    composer create-project modx/revolution ${WEBROOT}/www 3.x-pl --ignore-platform-reqs
    mv ${WEBROOT}/www/* ${WEBROOT}/
    rm -rf ${WEBROOT}/www
    # git clone http://github.com/modxcms/revolution.git -b 3.x .
    # rm -rf ${WEBROOT}/.git
    
    echo "Фиксим права для MODX..."
    
    # Владелец (может не сработать на Windows mount — это ок)
    chown -R ${APACHE_USER}:${APACHE_GROUP} ${WEBROOT} 2>/dev/null || true
    
    # Права на директории
    find ${WEBROOT} -type d -exec chmod 755 {} \; 2>/dev/null || true
    
    # Права на файлы
    find ${WEBROOT} -type f -exec chmod 644 {} \; 2>/dev/null || true
    
    # Отдельно даём права на запись для важных директорий MODX
    chmod -R 775 \
    ${WEBROOT}/core/cache \
    ${WEBROOT}/core/packages \
    ${WEBROOT}/core/components \
    ${WEBROOT}/assets/components \
    2>/dev/null || true
    
    echo "Права применены"
    
    # установка modx
    echo " Установка MODX..."
    cp /tmp/config.xml ${WEBROOT}/setup/
    php ${WEBROOT}/setup/index.php --installmode=new
    
    echo "Настраиваем .htaccess..."
    
    if [ -f "${WEBROOT}/ht.access" ] && [ ! -f "${WEBROOT}/.htaccess" ]; then
        cp "${WEBROOT}/ht.access" "${WEBROOT}/.htaccess"
        echo "Создан ${WEBROOT}/.htaccess"
    fi
    
    if [ -f "${WEBROOT}/core/ht.access" ] && [ ! -f "${WEBROOT}/core/.htaccess" ]; then
        cp "${WEBROOT}/core/ht.access" "${WEBROOT}/core/.htaccess"
        echo "Создан ${WEBROOT}/core/.htaccess"
    fi
    
    # установка gitify
    echo " Установка Gitify..."
    composer global config policy.advisories.block false && composer global require modmore/gitify:^2
    export PATH="$PATH:/root/.composer/vendor/bin"
    
    
    if [ ! -d "${WEBROOT}/_data" ] || [ ! -f "${WEBROOT}/.gitify" ]; then
        echo "Клонируем Gitify-проект..."
        
        rm -rf ${GITIFY_TMP}
        git clone ${GITIFY_REPO} ${GITIFY_TMP}
        
        echo "Копируем Gitify-файлы в MODX..."
        cp -a ${GITIFY_TMP}/_data ${WEBROOT}/
        cp -a ${GITIFY_TMP}/.gitify ${WEBROOT}/
        
        chown -R ${APACHE_USER}:${APACHE_GROUP} ${WEBROOT}/_data ${WEBROOT}/.gitify 2>/dev/null || true
    else
        echo "Gitify-файлы уже есть, пропускаем clone/copy"
    fi
    
    # Импорт Gitify
    echo "Запускаем Gitify import/build..."
    
    cd ${WEBROOT}
    # export PATH="$PATH:/root/.composer/vendor/bin:/root/.config/composer/vendor/bin"
    export PATH="$PATH:/root/.composer/vendor/bin:/root/.config/composer/vendor/bin"
    gitify -v
    gitify package:install --all
    gitify build
    
    
    # Финальные права
    chown -R ${APACHE_USER}:${APACHE_GROUP} ${WEBROOT} 2>/dev/null || true
    
    echo "Фиксим pdotools..."
    cd ${WEBROOT}/core/components/pdotools/
    composer install --no-dev --ignore-platform-reqs
    
    
    if [ -z "${GITHUB_TOKEN}" ]; then
        echo "ERROR: GITHUB_TOKEN is not set"
        exit 1
    fi
    
    echo "Клонируем приватный GitHub-репозиторий..."
    rm -rf "${PRIVATE_TMP}"
    git clone "https://x-access-token:${GITHUB_TOKEN}@${PRIVATE_REPO}" "${PRIVATE_TMP}"
    echo "Копируем содержимое в ${WEBROOT}, исключая .git..."
    cd "${PRIVATE_TMP}"
    tar --exclude='.git' -cf - . | tar -xf - -C "${WEBROOT}"
    rm -rf "${PRIVATE_TMP}"
fi
export PATH="$PATH:/root/.composer/vendor/bin:/root/.config/composer/vendor/bin"
# Запуск Apache
exec apache2ctl -D FOREGROUND


