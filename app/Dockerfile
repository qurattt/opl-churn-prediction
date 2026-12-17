# Берём лёгкий образ Linux с установленным Python 3.12
FROM python:3.12-slim

# Рабочая папка внутри контейнера, дальше все команды выполняются в ней
WORKDIR /app

# Ставим системную библиотеку libgomp1, она нужна CatBoost для многопоточности
RUN apt-get update && apt-get install -y libgomp1 \
    && rm -rf /var/lib/apt/lists/*

# Сначала копируем только список пакетов, чтобы Docker кэшировал их установку
COPY requirements-api.txt .

# Устанавливаем зависимости сервиса без хранения кэша pip, чтобы образ был легче
RUN pip install --no-cache-dir -r requirements-api.txt

# Копируем код API и обученную модель с её настройками
COPY app ./app
COPY models ./models

# Указываем порт, на котором работает сервис (для документации)
EXPOSE 8000

# Запускаем сервер, адрес 0.0.0.0 нужен, чтобы контейнер принимал запросы снаружи
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]