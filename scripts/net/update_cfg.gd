class_name UpdateCfg
## Откуда игра берёт обновления. Пока REPO или KEY пустые, автообновление выключено.
## KEY вписывает tools/release.sh при первом запуске.

const REPO := "Asd1if/starless-dawn"        # "логин/репозиторий" на GitHub, выпуски должны быть открытыми
const KEY := "-----BEGIN PUBLIC KEY-----\nMIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAnGjkk68Uv1Ul8uSfAdgK\nRsr8aCHk5xD3TP/Qs8rRgYy63uN1G2J6ohzKBk6HKx6iuHKI2IHt+o5R+z0IPO13\nT16Kag9zQmjI9+zYqMSrgLruqKkuCcO32KHwBxHLIZYFrn9f8tz+pOVDobm1tyhV\nc4+Jyan2LnuCZTfXHzW9bsqbUSOgfh1n1u6OOWT7mbFD6dpSg2CFPrRlBJ8Yv3Sw\nepB1caSdA8QO9Hab1wz9gkl4uVw2IJcr+m3YEwEeHuelYJNSs5VnfSfFAqQLO19A\nXq5fPkJQhDEVaZG5h+77RmHYAi0eHFmftnE9u8gN1oUUriDNX+Duv4yxIbAtj0/u\nPvxyIBS4H1Z9qWyK1S+207jVYKYWQ6/LJT5xsbRvcg9mbtpnhzLLsNHkMF1EEhCY\nnR21bbLoFJ4BoWKxhRQ44DqAmYfAzkGXd/vKR5+8lwL+hMLX63SHKAwyqpQPoViP\n9bsyqdun6RUxM3VBzbPzSEH8lpVwcWbtDSQfFriHSXnfAgMBAAE=\n-----END PUBLIC KEY-----\n"         # открытый ключ: им игра проверяет, что обновление выпустил ты
