from typing import Literal, Optional
from pydantic import BaseModel, Field

class StartInput(BaseModel):
    """Признаки одного старта спортсмена."""
    meets_before: int = Field(ge=0, description="Число прошлых стартов")
    days_since_prev: Optional[float] = Field(None, ge=0, description="Дней с прошлого старта (пусто для первого)")
    career_days: int = Field(ge=0, description="Дней с первого старта")
    bench_wilks: Optional[float] = Field(None, description="Жим в коэффициентах Вилкса")
    bench_per_kg: Optional[float] = Field(None, description="Жим на кг собственного веса")
    bench_vs_max: Optional[float] = Field(None, description="Жим относительно максимума прошлых стартов")
    is_pr: Optional[int] = Field(None, ge=0, le=1, description="Личный рекорд: 1 да, 0 нет")
    cur_age: Optional[float] = Field(None, ge=0, le=100, description="Возраст (пусто, если не указан)")
    federation: str = Field(description="Название федерации, например USAPL")
    sex: Literal["M", "F"]
    tested: str = Field("unknown", description="Допинг-контроль: Yes, No или unknown")
    cur_event: Literal["B", "SBD"]

class PredictionOut(BaseModel):
    churn_probability: float