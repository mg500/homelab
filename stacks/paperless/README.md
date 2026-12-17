# Paperless

Admin after the first start:

```sh
docker exec -it paperless python3 manage.py createsuperuser
```

Upload via the web UI, the app or `${DATA_ROOT}/paperless/consume`. For `.docx`, `.odt` or mails, add Tika and Gotenberg as services and set `PAPERLESS_TIKA_*`.
