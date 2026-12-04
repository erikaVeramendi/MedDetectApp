from sqlalchemy.orm import declarative_base

Base = declarative_base()

# Importar modelos del portal del paciente para garantizar su registro en Base.metadata
from ..models import portal  # noqa: E402, F401
