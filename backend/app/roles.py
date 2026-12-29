from enum import Enum


class Role(str, Enum):
    patient = "patient"
    doctor = "doctor"
    hospital = "hospital"
    pharmacy = "pharmacy"
    nurse = "nurse"
    ambulance_provider = "ambulance_provider"
    diagnostic_centre = "diagnostic_centre"
    admin = "admin"


PROVIDER_ROLES: tuple[Role, ...] = (
    Role.doctor,
    Role.hospital,
    Role.pharmacy,
    Role.nurse,
    Role.ambulance_provider,
    Role.diagnostic_centre,
)

ROLE_COLLECTIONS: dict[Role, str] = {
    Role.doctor: "doctors",
    Role.hospital: "hospitals",
    Role.pharmacy: "pharmacies",
    Role.nurse: "nurses",
    Role.ambulance_provider: "ambulances",
    Role.diagnostic_centre: "diagnostic_centres",
}

ROLE_LABELS: dict[Role, str] = {
    Role.patient: "Patient",
    Role.doctor: "Doctor",
    Role.hospital: "Hospital",
    Role.pharmacy: "Pharmacy",
    Role.nurse: "Nurse",
    Role.ambulance_provider: "Ambulance Provider",
    Role.diagnostic_centre: "Diagnostic Centre",
    Role.admin: "Administrator",
}


def parse_role(value: str | None, default: Role = Role.patient) -> Role:
    if not value:
        return default
    try:
        return Role(value)
    except ValueError:
        return default
