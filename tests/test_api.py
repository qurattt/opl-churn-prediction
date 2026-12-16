import pytest
from fastapi.testclient import TestClient
from app.main import app # импортируем переменную app (приложение FastAPI) из файла main папки app 

client = TestClient(app)  # «браузер» для проверки API - отправляет автоматические запросы на прямую в приложение app прямо из кода

# Берем тестовые данные, для которых мы знаем предсказания из ноутбука (раздел "Примеры предсказаний (эталон для тестов API)")
NEWBIE = {
    "meets_before":0,"days_since_prev":None,"bench_wilks":49.63,"cur_age":19.5,
    "career_days":0,"is_pr":None,"bench_vs_max":None,"bench_per_kg":0.74,
    "federation":"USAPL","sex":"F","tested":"Yes","cur_event":"SBD"
    } # Новичок (0 прошлых стартов)
EXPERIENCED = {
    "meets_before":10,"days_since_prev":7.0,"bench_wilks":87.29,"cur_age":21.5,
    "career_days":1099,"is_pr":0.0,"bench_vs_max":1.0,"bench_per_kg":1.297,
    "federation":"EPF","sex":"F","tested":"Yes","cur_event":"SBD"
    } # Опытный (10 и более стартов)

def get_proba(payload): 
    """Вспомогательная функция (нужна, чтобы не писать одно и то же для каждого теста)"""
    response = client.post("/predict", json=payload) # Отправляем данные payload "в работу" на /predict (аналогично Execute)
    assert response.status_code == 200 # Проверяем, выполнен ли запрос (ответил ли API "ок"), иначе генерируется исключение AssertionError
    return response.json()["churn_probability"] # Возвращает ответ в виде числа - значения по ключу "churn_probability" словаря

def test_ping():
    """Проверка работоспособности: /ping отвечает кодом 200 и статусом 'ok'""" 
    response = client.get("/ping")
    assert response.status_code == 200
    assert response.json() == {"status": "ok"}

def test_predict_returns_probability():
    """Проверка корректности выдаваемого результата - вероятность должна быть в интервале от 0 до 1"""
    assert 0 <= get_proba(NEWBIE) <= 1

def test_newbie_riskier_than_experienced():
    """Проверка логики модели - у новичка вероятность ухода должна быть выше"""
    assert get_proba(NEWBIE) > get_proba(EXPERIENCED)

def test_matches_notebook():
    """Проверка ошибки в подготовке данных внутри API - равно ли выдаваемое API число значению из ноутбука при тех же вводных данных"""
    assert get_proba(NEWBIE) == pytest.approx(0.43987, abs=1e-3)

def test_negative_meets_before_rejected():
    """Проверка защиты от некорректных данных - число предыдущих стартов не может быть отрицательным"""
    bad = {**NEWBIE, "meets_before": -1} # Создаем копию словаря и подменяем одно поле
    assert client.post("/predict", json=bad).status_code == 422

def test_unknown_sex_rejected():
    """Проверка защиты от некорректных данных - в некоторых полях могут быть только определенные значения"""
    bad = {**NEWBIE, "sex": "X"} # Для sex допустимо только M или F
    assert client.post("/predict", json=bad).status_code == 422

def test_missing_required_field_rejected():
    """Проверка защиты от некорректных данных - недопустимо отсутствие обязательных полей, например 'federation'"""
    bad = {k: v for k, v in NEWBIE.items() if k != "federation"}
    assert client.post("/predict", json=bad).status_code == 422