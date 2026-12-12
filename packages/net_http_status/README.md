# net_http_status

Pure-Redblue HTTP status code utilities.

## API

### `status_reason_phrase(code)`

Returns the standard reason phrase for a known HTTP status code, or `nothing` for unknown/invalid input.

```redblue
import net_http_status
say net_http_status.status_reason_phrase(200)  # OK
say net_http_status.status_reason_phrase(404)  # Not Found
```

### `is_success_status(code)`

Returns `yes` for 2xx status codes, otherwise `no`.

### `is_redirect_status(code)`

Returns `yes` for 3xx status codes, otherwise `no`.

### `is_error_status(code)`

Returns `yes` for 4xx and 5xx status codes, otherwise `no`.

## Tests

```bash
rb test packages/net_http_status/tests/net_http_status_test.rb
```

## License

MIT
