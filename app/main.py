import json
from pathlib import Path

import pandas as pd
from catboost import CatBoostClassifier
from fastapi import FastAPI

from app.schemas import StartInput, PredictionOut

MODELS_DIR = Path(__file__).resolve().parent.parent / "models" # Создаем объект Path - удобный инструмент для работы с файлами папки models
# __file__ - путь к текущему файлу, resolve() - превращение пути в полный адрес от от корня диска, parent - поднимаемся на уровень выше в пути файла


# Загружаем всё один раз при запуске сервиса
model = CatBoostClassifier() # Создаем пустую модель
model.load_model(MODELS_DIR / "model.cbm") # Загружаем в пустую модель обученные деревья из файла модели ноутбука
features = json.load(open(MODELS_DIR / "features.json")) # Загружаем порядок колонок модели
top_fed = set(json.load(open(MODELS_DIR / "top_fed.json"))) # 15 крупных федераций
cat_features = ["federation_grp", "sex", "tested", "cur_event"] # Категориальные признаки
num_features = [f for f in features if f not in cat_features] # Числовые признаки

app = FastAPI(title="OPL churn prediction")

# Проверка, запущен ли сервис и отвечает ли он на запросы
@app.get("/ping")
def ping():
    return {"status": "ok"}

@app.post("/predict", response_model=PredictionOut)
def predict(start: StartInput): # Функция отвечает на POST-запросы: данные запроса должны подходить под схему StartInput, 
                                # Pydantic их проверяет, PredictionOut задает форму ответа
    row = start.model_dump(mode="json") # model_dump - метод Pydantic, превращает объект со схемой в обычный словарь
                                        # mode="json" - вревращает содержимое объекта схемы в простые типы - числа, строки, None,
                                        # иначе, некоторые значения остаются "особыми" объектами Pydantic
    row["age_missing"] = int(row["cur_age"] is None) # Создаем флаг для отсутствующих значений для возраста
    federation = row.pop("federation") # pop достает из словаря название федерации и удаляет его
    row["federation_grp"] = federation if federation in top_fed else "other" # Создаем ключ "federation_grp" (как в features) - если федерация в топ-15 оставляем, иначе - other

    X = pd.DataFrame([row])[features] # Собираем таблицу из 1 строки, [features] расставляет колонки в том порядке, в котором их ждет модель
    X[num_features] = X[num_features].astype(float) # None числовых признаков превращаем в NaN
    proba = model.predict_proba(X)[0, 1] # Предсказание вероятности ухода (0 - номер строки, 1 - номер колонки (вероятностть ухода))
    return {"churn_probability": float(proba)} # Возвращаем результат, float преобразует число из numpy