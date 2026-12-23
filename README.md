# домашки по devops

за основу взяла [пример с пары](https://github.com/yulyaaamih/demo-app-for-dokku). приложение на fastapi считает посещения страниц.

1. настроила деплой в dokku через github actions. счётчики хранятся в redis.
2. вывела метрики и логи в grafana. запросы смотрю в jaeger. запуск в powershell через `./demo.ps1`.
3. развернула в k3s две копии приложения и postgres с репликой. настроила ежедневный бэкап. запуск через `./cluster.ps1`.
4. добавила [проверку секретов](.github/workflows/deploy.yml). если gitleaks что-то находит, деплой не запускается.
5. создала виртуалку через terraform и поставила nginx через ansible. запуск в wsl через `bash infra/run.sh web`.
